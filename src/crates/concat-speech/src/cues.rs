// SPDX-License-Identifier: AGPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Jareer and Concat contributors

//! Words into short caption cues, for AutoSub.
//!
//! Both functions are pure, so they are tested here without whisper: the
//! token walk lives in [`crate::transcribe`], which hands over plain
//! (text, t0, t1) triples, and the splitter takes finished [`Word`]s.
//!
//! A cue is what one title clip shows: a few words, short enough to read at
//! a glance and gone before the next idea starts - the TikTok caption shape
//! from the captions skill (1-3 words a line, about a second a cue, never
//! still for more than two seconds, never split mid-word).

use serde::Serialize;

use crate::transcribe::{Segment, Word};

/// Most words a cue holds: three, so a line stays readable at a glance.
const MAX_WORDS: usize = 3;
/// Most characters a cue holds, counted in characters (not bytes - Vietnamese
/// is multi-byte): about what two lines of broadcast subtitle hold, the same
/// cap the captions sheet wraps at.
const MAX_CHARS: usize = 42;
/// Longest a cue may run, in seconds: past this a line has hung long enough
/// to feel still, even with karaoke moving inside it.
const MAX_SPAN: f64 = 2.0;
/// A silence this long between two words is a phrase break, not a pause
/// inside one.
const MAX_GAP: f64 = 0.5;
/// The cue's target length, in seconds: at about three words a second this
/// still packs the three-word cue (~0.9 s); slow speech breaks earlier.
/// A single slow word may run past it alone - it is a target, not a cap.
const SOFT_SPAN: f64 = 1.0;
/// Most characters a Chinese cue holds: ten, so a line stays readable at a
/// glance at the caption's size - about what fits on one 9:16 line at the
/// small size. A Chinese cue's words are single characters (see [`is_cjk`]),
/// so this is also its word cap: the three-word cap of a spaced script
/// would cut a Chinese cue after three characters.
const MAX_CHARS_ZH: usize = 10;
/// Most words a Chinese cue holds: ten single characters, the same as its
/// character cap.
const MAX_WORDS_ZH: usize = 10;

/// One short caption line cut from words: what one title clip shows.
#[derive(Serialize, Clone, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Cue {
    /// Seconds from the window's start.
    pub start: f64,
    /// Seconds from the window's start.
    pub end: f64,
    /// The words, joined as they read: single spaces in a spaced script,
    /// no spaces between ideographs - see [`join_words`].
    pub text: String,
    /// The words the line was cut from, with their timings - what the
    /// karaoke highlight reads to know when each word is spoken.
    #[serde(default)]
    pub words: Vec<Word>,
}

/// A CJK ideograph: the character of Chinese, and of the scripts that
/// share its blocks. Punctuation (，。！？、…) and fullwidth forms are NOT
/// ideographs: they stick to the character before them, the way a comma
/// sticks to the word before it in a spaced script.
pub fn is_cjk(c: char) -> bool {
    matches!(c as u32,
        0x3400..=0x4DBF | 0x4E00..=0x9FFF | 0xF900..=0xFAFF | 0x20000..=0x2A6DF)
}

/// Whether a token's bytes hold a CJK ideograph: decoded lossily, so a
/// character split across two tokens reads as U+FFFD on each half and does
/// NOT start a new word - the halves join into the one word, the way a
/// Vietnamese letter split across two tokens does.
fn token_has_cjk(bytes: &[u8]) -> bool {
    String::from_utf8_lossy(bytes).chars().any(is_cjk)
}

/// Whisper's tokens into words.
///
/// Tokens arrive as raw byte pieces, and the bytes join before anything is
/// decoded: a Vietnamese letter is several bytes, and whisper's BPE can
/// split it across two tokens. Decoding each token alone would turn both
/// halves into U+FFFD - the bytes must join first, then the whole word is
/// decoded once (`String::from_utf8_lossy`, so a stray bad byte still yields
/// a word instead of failing the run).
///
/// A token is one BPE piece: " Huy" starts a word, "ền" continues it, ","
/// sticks to the word before it. So a new word starts at a leading space
/// byte, after a whitespace-only token (a boundary with no text of its own),
/// or when no word is open; anything else appends to the current word.
/// Tokens whose trimmed bytes are empty, or that look special
/// (`[_TT_123]`, `[_SOT_]`, `[_EOT_]`, `[_BLANK_]`...), are skipped.
///
/// Times come in centiseconds, like the segment's own. A token with no
/// usable time (t0 < 0, or t1 <= t0 - whisper emits t1 == t0 on some
/// pieces) leaves its word untimed, and untimed words are filled by an even
/// share of the gap between their timed neighbours - the segment's edges at
/// the ends, the whole segment when nothing is timed. Times are clamped
/// into the segment and kept in order.
pub fn words_from_tokens(tokens: Vec<(Vec<u8>, i64, i64)>, seg_start: f64, seg_end: f64) -> Vec<Word> {
    // Group token bytes into words, tracking each word's valid bounds.
    let mut groups: Vec<(Vec<Vec<u8>>, Vec<(f64, f64)>)> = Vec::new();
    let mut cur: Option<(Vec<Vec<u8>>, Vec<(f64, f64)>)> = None;
    let mut boundary = false;
    for (bytes, t0, t1) in tokens {
        if !bytes.is_empty() && bytes.iter().all(|byte| byte.is_ascii_whitespace()) {
            // An all-whitespace token: a word boundary, no text of its own.
            if let Some(group) = cur.take() {
                groups.push(group);
            }
            boundary = true;
            continue;
        }
        let trimmed = bytes.trim_ascii();
        if trimmed.is_empty() || trimmed.starts_with(b"[_") {
            continue;
        }
        let bounds = if t0 >= 0 && t1 > t0 {
            Some((t0 as f64 / 100.0, t1 as f64 / 100.0))
        } else {
            None
        };
        let starts_word = cur.is_none()
            || boundary
            || bytes.first() == Some(&b' ')
            || token_has_cjk(&bytes);
        if starts_word {
            if let Some(group) = cur.take() {
                groups.push(group);
            }
            cur = Some((vec![bytes], bounds.into_iter().collect()));
        } else {
            let group = cur.as_mut().expect("a word is open for a continuation");
            group.0.push(bytes);
            if let Some(bound) = bounds {
                group.1.push(bound);
            }
        }
        boundary = false;
    }
    if let Some(group) = cur.take() {
        groups.push(group);
    }

    let mut words: Vec<Word> = Vec::new();
    let mut timed: Vec<bool> = Vec::new();
    for (parts, bounds) in groups {
        // Decode once, on the joined bytes: a letter split across two
        // tokens comes back whole.
        let joined: Vec<u8> = parts.concat();
        let text = String::from_utf8_lossy(&joined).trim().to_owned();
        if text.is_empty() {
            continue;
        }
        if !bounds.is_empty() {
            let start = bounds.iter().map(|bound| bound.0).fold(f64::INFINITY, f64::min);
            let end = bounds.iter().map(|bound| bound.1).fold(f64::NEG_INFINITY, f64::max);
            if end > start {
                words.push(Word { start, end, text });
                timed.push(true);
                continue;
            }
        }
        words.push(Word { start: 0.0, end: 0.0, text });
        timed.push(false);
    }

    // Fill untimed words by an even share of the gap between timed anchors.
    let n = words.len();
    if n == 0 {
        return words;
    }
    let timed_idx: Vec<usize> =
        timed.iter().enumerate().filter_map(|(i, t)| t.then_some(i)).collect();
    if timed_idx.is_empty() {
        let step = (seg_end - seg_start) / n as f64;
        for (i, word) in words.iter_mut().enumerate() {
            word.start = seg_start + step * i as f64;
            word.end = seg_start + step * (i + 1) as f64;
        }
    } else {
        let first = timed_idx[0];
        if first > 0 {
            let step = (words[first].start - seg_start) / first as f64;
            for i in 0..first {
                words[i].start = seg_start + step * i as f64;
                words[i].end = seg_start + step * (i + 1) as f64;
            }
        }
        for pair in timed_idx.windows(2) {
            let (a, b) = (pair[0], pair[1]);
            if b - a > 1 {
                // Split among the untimed words between, not counting the anchors.
                let step = (words[b].start - words[a].end) / (b - a - 1) as f64;
                for i in (a + 1)..b {
                    words[i].start = words[a].end + step * (i - a - 1) as f64;
                    words[i].end = words[a].end + step * (i - a) as f64;
                }
            }
        }
        let last = *timed_idx.last().expect("a timed word exists");
        if last + 1 < n {
            let step = (seg_end - words[last].end) / (n - 1 - last) as f64;
            for i in (last + 1)..n {
                words[i].start = words[last].end + step * (i - last - 1) as f64;
                words[i].end = words[last].end + step * (i - last) as f64;
            }
        }
    }
    // Clamp into the segment and keep the order: a filled time never runs
    // before the word ahead of it.
    let mut prev_end = seg_start;
    for word in &mut words {
        word.start = word.start.max(prev_end).min(seg_end);
        word.end = word.end.max(word.start).min(seg_end);
        prev_end = word.end;
    }
    split_cjk_words(words)
}

/// A Chinese word longer than one character splits into its characters,
/// each with an even share of the word's time: the karaoke highlight moves
/// character by character, and the title layout cuts a Chinese line into
/// one box per character too, so the highlight's boxes and the word's boxes
/// stay one-to-one. A word that mixes ideographs with other characters (a
/// digit, a Latin letter, punctuation stuck to the character before it)
/// stays whole.
fn split_cjk_words(words: Vec<Word>) -> Vec<Word> {
    let mut out = Vec::with_capacity(words.len());
    for word in words {
        let chars: Vec<char> = word.text.chars().collect();
        if chars.len() > 1 && chars.iter().all(|&c| is_cjk(c)) {
            let n = chars.len() as f64;
            let span = word.end - word.start;
            for (i, c) in chars.into_iter().enumerate() {
                out.push(Word {
                    start: word.start + span * i as f64 / n,
                    end: word.start + span * (i as f64 + 1.0) / n,
                    text: c.to_string(),
                });
            }
        } else {
            out.push(word);
        }
    }
    out
}

/// Words into short cues, in time order.
///
/// Greedy: keep adding words while the cue holds at most [`MAX_WORDS`]
/// words, [`MAX_CHARS`] characters, [`MAX_SPAN`] seconds, and the gap to the
/// next word stays under [`MAX_GAP`] - and break after a sentence-ending
/// word, or when the cue would run past the [`SOFT_SPAN`] target with two
/// words already in it. A word longer than every cap still gets its own cue:
/// a cue is never split mid-word.
///
/// A Chinese cue is cut by characters instead: its first word is a single
/// ideograph, so the cue it opens holds at most [`MAX_WORDS_ZH`] words and
/// [`MAX_CHARS_ZH`] characters, joined with no spaces (see [`join_words`]).
pub fn words_to_cues(words: &[Word]) -> Vec<Cue> {
    if words.is_empty() {
        return Vec::new();
    }
    let mut runs: Vec<Vec<usize>> = Vec::new();
    let mut cur: Vec<usize> = vec![0];
    for i in 1..words.len() {
        let prev = &words[*cur.last().expect("a word is in the cue")];
        // A Chinese cue is cut by characters, not words: its first word is
        // a single ideograph, so the cue it opens is a Chinese one.
        let cjk = words[cur[0]].text.chars().next().is_some_and(is_cjk);
        let max_words = if cjk { MAX_WORDS_ZH } else { MAX_WORDS };
        let max_chars = if cjk { MAX_CHARS_ZH } else { MAX_CHARS };
        let text = join_words(
            cur.iter()
                .map(|&j| words[j].text.as_str())
                .chain(std::iter::once(words[i].text.as_str())),
        );
        let span = words[i].end - words[cur[0]].start;
        let gap = words[i].start - prev.end;
        let ends_sentence = prev
            .text
            .chars()
            .last()
            .is_some_and(|c| matches!(c, '.' | '!' | '?' | '…' | '。' | '！' | '？'));
        if cur.len() >= max_words
            || text.chars().count() > max_chars
            || span > MAX_SPAN
            || gap > MAX_GAP
            || ends_sentence
            || (span > SOFT_SPAN && cur.len() >= 2)
        {
            runs.push(std::mem::take(&mut cur));
            cur = vec![i];
        } else {
            cur.push(i);
        }
    }
    runs.push(cur);
    runs
        .into_iter()
        .map(|run| Cue {
            start: words[run[0]].start,
            end: words[*run.last().expect("a word is in the cue")].end,
            text: join_words(run.iter().map(|&j| words[j].text.as_str())),
            words: run.iter().map(|&j| words[j].clone()).collect(),
        })
        .collect()
}

/// Phrases whisper hears wrong on Tai's voice, and what Tai actually said.
/// Applied to a run's segments after transcription, before the cues are cut
/// (see [`correct_segments`]).
///
/// Each entry is a phrase: the words whisper heard, and the words Tai said.
/// Matching is case-insensitive and word by word, so "xe" on its own (a
/// motorbike) is never rewritten - only "xe cho" (share with) is. The two
/// sides need not have the same word count; a correction that changes the
/// count takes an even share of the span's time, the way untimed words do.
/// Approved by Tai 2026-11-21 (v1: these four).
const CORRECTIONS: &[(&str, &str)] = &[
    ("xe cho", "share cho"),
    ("thay thế cấp", "thay thế Capcut"),
    ("report tên là", "repo tên là"),
    ("sự diện", "sĩ diện"),
];

/// Rewrites a run's words where whisper heard a phrase wrong (see
/// [`CORRECTIONS`]): the words' texts change, their timings do not. A
/// correction that changes the word count takes an even share of the span's
/// time. Returns true when anything changed. Matching is case-insensitive;
/// the replacement keeps the table's own capitalisation ("Capcut").
pub fn correct_words(words: &mut Vec<Word>) -> bool {
    // (misheard words, lowercased for matching; correct words, as written),
    // longest misheard phrase first so it wins over a shorter prefix of it.
    let mut table: Vec<(Vec<String>, Vec<String>)> = CORRECTIONS
        .iter()
        .map(|&(from, to)| {
            (
                from.split_whitespace().map(str::to_lowercase).collect(),
                to.split_whitespace().map(ToOwned::to_owned).collect(),
            )
        })
        .collect();
    table.sort_by_key(|(from, _)| std::cmp::Reverse(from.len()));

    let mut changed = false;
    let mut i = 0;
    while i < words.len() {
        let mut hit: Option<(usize, Vec<String>)> = None;
        for (from, to) in &table {
            if i + from.len() > words.len() {
                continue;
            }
            let matches = words[i..i + from.len()]
                .iter()
                .zip(from.iter())
                .all(|(word, want)| word.text.to_lowercase() == *want);
            if matches {
                hit = Some((from.len(), to.clone()));
                break;
            }
        }
        let Some((from_len, to_words)) = hit else {
            i += 1;
            continue;
        };
        let to_len = to_words.len();
        // The span's time: first matched word's start to last matched
        // word's end.
        let start = words[i].start;
        let end = words[i + from_len - 1].end;
        if to_len == from_len {
            // Same count: rewrite in place, timings untouched.
            for (j, text) in to_words.into_iter().enumerate() {
                words[i + j].text = text;
            }
        } else {
            // A different count: an even share of the span, the way
            // untimed words are timed.
            let step = (end - start) / to_len as f64;
            let replacement: Vec<Word> = to_words
                .into_iter()
                .enumerate()
                .map(|(j, text)| Word {
                    start: start + step * j as f64,
                    end: start + step * (j + 1) as f64,
                    text,
                })
                .collect();
            words.splice(i..i + from_len, replacement);
        }
        changed = true;
        // Skip past the replacement, so corrected words are never re-matched.
        i += to_len;
    }
    changed
}

/// Rewrites a run's segments where whisper heard a phrase wrong (see
/// [`CORRECTIONS`]): the words' texts change, their timings do not, and a
/// segment whose words changed gets its text rebuilt from them, so the
/// transcript lines (which read the text) and the cues (which read the
/// words) agree. A segment with nothing to correct is left untouched.
pub fn correct_segments(segments: &mut [Segment]) {
    for segment in segments {
        if correct_words(&mut segment.words) {
            // Vietnamese is space-separated and the table is Vietnamese
            // and English loanwords, so a single-space join is the text.
            segment.text = segment
                .words
                .iter()
                .map(|word| word.text.as_str())
                .collect::<Vec<_>>()
                .join(" ");
        }
    }
}

/// Words joined as a cue reads them: single spaces between words of a
/// spaced script, and no space where an ideograph meets its neighbour -
/// a Chinese line has no spaces at all. A space goes in between two word
/// characters when either side is not a character that joins without one,
/// so "hello world", "Hello 你好" and "你好 world" all read with a space,
/// while "你好", "你好。" and "2024年" read without one.
fn join_words<'a>(words: impl Iterator<Item = &'a str>) -> String {
    let mut out = String::new();
    let mut prev_last: Option<char> = None;
    for word in words {
        if let (Some(last), Some(first)) = (prev_last, word.chars().next()) {
            if last.is_alphanumeric()
                && first.is_alphanumeric()
                && (!joins_without_space(last) || !joins_without_space(first))
            {
                out.push(' ');
            }
        }
        out.push_str(word);
        prev_last = word.chars().last();
    }
    out
}

/// Whether a character joins to its neighbour without a space: a CJK
/// ideograph, CJK punctuation, or a digit (Chinese writes "2024年" with
/// no space). Used by [`join_words`] only.
fn joins_without_space(c: char) -> bool {
    is_cjk(c) || matches!(c as u32, 0x3000..=0x303F | 0xFF00..=0xFFEF) || c.is_ascii_digit()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn word(text: &str, start: f64, end: f64) -> Word {
        Word { start, end, text: text.to_owned() }
    }

    fn tokens(pieces: &[(&str, i64, i64)]) -> Vec<(Vec<u8>, i64, i64)> {
        pieces.iter().map(|(text, t0, t1)| (text.as_bytes().to_vec(), *t0, *t1)).collect()
    }

    /// Cues compare with a 1e-9 tolerance on their times: cue ends come from
    /// word ends, and word ends come from float arithmetic (the round-14
    /// float lesson - never `==` on a computed float). Text still compares
    /// exactly.
    fn assert_cues_eq(got: &[Cue], want: &[Cue]) {
        assert_eq!(got.len(), want.len(), "different cue counts: {got:?} vs {want:?}");
        for (got, want) in got.iter().zip(want.iter()) {
            assert!((got.start - want.start).abs() < 1e-9, "cue start differs: {got:?} vs {want:?}");
            assert!((got.end - want.end).abs() < 1e-9, "cue end differs: {got:?} vs {want:?}");
            assert_eq!(got.text, want.text, "cue text differs: {got:?} vs {want:?}");
            assert_eq!(got.words.len(), want.words.len(), "different word counts: {got:?} vs {want:?}");
            for (gw, ww) in got.words.iter().zip(want.words.iter()) {
                assert!((gw.start - ww.start).abs() < 1e-9, "word start differs: {got:?} vs {want:?}");
                assert!((gw.end - ww.end).abs() < 1e-9, "word end differs: {got:?} vs {want:?}");
                assert_eq!(gw.text, ww.text, "word text differs: {got:?} vs {want:?}");
            }
        }
    }

    #[test]
    fn tokens_group_into_words() {
        assert_eq!(
            words_from_tokens(tokens(&[(" Hello", 0, 50), (" world", 50, 120)]), 0.0, 1.2),
            vec![word("Hello", 0.0, 0.5), word("world", 0.5, 1.2)]
        );
    }

    #[test]
    fn subword_pieces_join_into_one_word() {
        assert_eq!(
            words_from_tokens(tokens(&[(" Huy", 0, 30), ("ền", 30, 60), (" Ấn", 60, 100)]), 0.0, 1.0),
            vec![word("Huyền", 0.0, 0.6), word("Ấn", 0.6, 1.0)]
        );
    }

    #[test]
    fn punctuation_sticks_to_the_word_before_it() {
        assert_eq!(
            words_from_tokens(tokens(&[(" Ấn", 0, 50), (",", 50, 60), (" đây", 60, 100)]), 0.0, 1.0),
            vec![word("Ấn,", 0.0, 0.6), word("đây", 0.6, 1.0)]
        );
    }

    #[test]
    fn special_tokens_are_skipped() {
        assert_eq!(
            words_from_tokens(tokens(&[("[_TT_123]", 0, 0), (" Hello", 0, 50), ("[_EOT_]", -1, -1)]), 0.0, 0.5),
            vec![word("Hello", 0.0, 0.5)]
        );
    }

    #[test]
    fn a_whitespace_token_is_a_word_boundary() {
        assert_eq!(
            words_from_tokens(tokens(&[("Hello", 0, 50), (" ", 50, 55), ("world", 55, 100)]), 0.0, 1.0),
            vec![word("Hello", 0.0, 0.5), word("world", 0.55, 1.0)]
        );
    }

    #[test]
    fn untimed_words_share_the_segment_evenly() {
        assert_eq!(
            words_from_tokens(tokens(&[(" Hello", -1, -1), (" world", -1, -1)]), 0.0, 2.0),
            vec![word("Hello", 0.0, 1.0), word("world", 1.0, 2.0)]
        );
    }

    #[test]
    fn an_untimed_word_fills_the_gap_between_timed_ones() {
        assert_eq!(
            words_from_tokens(tokens(&[(" A", 0, 50), (" B", -1, -1), (" C", 100, 150)]), 0.0, 1.5),
            vec![word("A", 0.0, 0.5), word("B", 0.5, 1.0), word("C", 1.0, 1.5)]
        );
    }

    #[test]
    fn a_zero_length_token_has_no_time() {
        assert_eq!(
            words_from_tokens(tokens(&[(" A", 50, 50), (" B", 100, 150)]), 0.0, 1.5),
            vec![word("A", 0.0, 1.0), word("B", 1.0, 1.5)]
        );
    }

    #[test]
    fn a_vietnamese_letter_split_across_two_tokens_survives() {
        // "ế" (U+1EBF) is three bytes; whisper's BPE can split it across two
        // tokens. Decoding each token alone would turn both halves into
        // U+FFFD - the bytes must join before the word is decoded. This is
        // the exact failure the real-audio test caught on S2.wav.
        let tokens = vec![
            (b" ti".to_vec(), 0, 30),
            (vec![0xE1, 0xBA], 30, 45),
            (vec![0xBF, b'n', b'g'], 45, 60),
        ];
        assert_eq!(
            words_from_tokens(tokens, 0.0, 0.6),
            vec![word("tiếng", 0.0, 0.6)]
        );
    }

    #[test]
    fn no_tokens_means_no_words() {
        assert!(words_from_tokens(Vec::new(), 0.0, 1.0).is_empty());
    }

    #[test]
    fn empty_and_untimed_edges_fill_from_the_segment() {
        assert_eq!(
            words_from_tokens(tokens(&[("", 0, 10), (" Hi", 10, 50)]), 0.0, 0.5),
            vec![word("Hi", 0.1, 0.5)]
        );
        assert_eq!(
            words_from_tokens(tokens(&[(" A", -1, -1), (" B", 50, 100)]), 0.0, 1.0),
            vec![word("A", 0.0, 0.5), word("B", 0.5, 1.0)]
        );
        assert_eq!(
            words_from_tokens(tokens(&[(" A", 0, 50), (" B", -1, -1)]), 0.0, 1.0),
            vec![word("A", 0.0, 0.5), word("B", 0.5, 1.0)]
        );
    }

    #[test]
    fn three_words_per_cue() {
        // 3.0 * 0.3 is 0.8999999999999999 in float, not 0.9 - hence the
        // tolerance compare (see `assert_cues_eq`).
        let words: Vec<Word> =
            (0..6).map(|i| word(&format!("w{i}"), i as f64 * 0.3, (i + 1) as f64 * 0.3)).collect();
        assert_cues_eq(
            &words_to_cues(&words),
            &[
                Cue {
                    start: 0.0,
                    end: 0.9,
                    text: "w0 w1 w2".to_owned(),
                    words: vec![word("w0", 0.0, 0.3), word("w1", 0.3, 0.6), word("w2", 0.6, 0.9)],
                },
                Cue {
                    start: 0.9,
                    end: 1.8,
                    text: "w3 w4 w5".to_owned(),
                    words: vec![word("w3", 0.9, 1.2), word("w4", 1.2, 1.5), word("w5", 1.5, 1.8)],
                },
            ],
        );
    }

    #[test]
    fn a_cue_holds_at_most_42_characters() {
        let words = vec![
            word("abcdefghij", 0.0, 0.3),
            word("klmnopqrst", 0.3, 0.6),
            word("uvwxyzabcd", 0.6, 0.9),
            word("efghijklmn", 0.9, 1.2),
        ];
        assert_eq!(
            words_to_cues(&words),
            vec![
                Cue {
                    start: 0.0,
                    end: 0.9,
                    text: "abcdefghij klmnopqrst uvwxyzabcd".to_owned(),
                    words: vec![
                        word("abcdefghij", 0.0, 0.3),
                        word("klmnopqrst", 0.3, 0.6),
                        word("uvwxyzabcd", 0.6, 0.9),
                    ],
                },
                Cue {
                    start: 0.9,
                    end: 1.2,
                    text: "efghijklmn".to_owned(),
                    words: vec![word("efghijklmn", 0.9, 1.2)],
                },
            ]
        );
    }

    #[test]
    fn a_sentence_end_breaks_the_cue() {
        let words = vec![
            word("Hello", 0.0, 0.3),
            word("world.", 0.3, 0.6),
            word("Next", 0.6, 0.9),
            word("day", 0.9, 1.2),
        ];
        assert_eq!(
            words_to_cues(&words),
            vec![
                Cue {
                    start: 0.0,
                    end: 0.6,
                    text: "Hello world.".to_owned(),
                    words: vec![word("Hello", 0.0, 0.3), word("world.", 0.3, 0.6)],
                },
                Cue {
                    start: 0.6,
                    end: 1.2,
                    text: "Next day".to_owned(),
                    words: vec![word("Next", 0.6, 0.9), word("day", 0.9, 1.2)],
                },
            ]
        );
    }

    #[test]
    fn a_pause_breaks_the_cue() {
        let words = vec![word("a", 0.0, 0.3), word("b", 0.9, 1.2), word("c", 1.2, 1.5)];
        assert_eq!(
            words_to_cues(&words),
            vec![
                Cue {
                    start: 0.0,
                    end: 0.3,
                    text: "a".to_owned(),
                    words: vec![word("a", 0.0, 0.3)],
                },
                Cue {
                    start: 0.9,
                    end: 1.5,
                    text: "b c".to_owned(),
                    words: vec![word("b", 0.9, 1.2), word("c", 1.2, 1.5)],
                },
            ]
        );
    }

    #[test]
    fn a_long_word_is_never_split() {
        let words = vec![
            word("supercalifragilisticexpialidocious", 0.0, 2.5),
            word("x", 2.5, 2.8),
        ];
        assert_eq!(
            words_to_cues(&words),
            vec![
                Cue {
                    start: 0.0,
                    end: 2.5,
                    text: "supercalifragilisticexpialidocious".to_owned(),
                    words: vec![word("supercalifragilisticexpialidocious", 0.0, 2.5)],
                },
                Cue {
                    start: 2.5,
                    end: 2.8,
                    text: "x".to_owned(),
                    words: vec![word("x", 2.5, 2.8)],
                },
            ]
        );
    }

    #[test]
    fn a_cue_aims_for_about_a_second() {
        let words = vec![word("a", 0.0, 0.4), word("b", 0.4, 0.8), word("c", 0.8, 1.2)];
        assert_eq!(
            words_to_cues(&words),
            vec![
                Cue {
                    start: 0.0,
                    end: 0.8,
                    text: "a b".to_owned(),
                    words: vec![word("a", 0.0, 0.4), word("b", 0.4, 0.8)],
                },
                Cue {
                    start: 0.8,
                    end: 1.2,
                    text: "c".to_owned(),
                    words: vec![word("c", 0.8, 1.2)],
                },
            ]
        );
    }

    #[test]
    fn no_words_means_no_cues() {
        assert!(words_to_cues(&[]).is_empty());
        assert_eq!(
            words_to_cues(&[word("only", 0.0, 0.4)]),
            vec![Cue {
                start: 0.0,
                end: 0.4,
                text: "only".to_owned(),
                words: vec![word("only", 0.0, 0.4)],
            }]
        );
    }

    #[test]
    fn chinese_tokens_are_one_word_per_character() {
        assert_eq!(
            words_from_tokens(
                tokens(&[("你", 0, 30), ("好", 30, 60), ("世", 60, 90), ("界", 90, 120)]),
                0.0,
                1.2
            ),
            vec![
                word("你", 0.0, 0.3),
                word("好", 0.3, 0.6),
                word("世", 0.6, 0.9),
                word("界", 0.9, 1.2),
            ]
        );
    }

    #[test]
    fn a_two_character_token_splits_evenly() {
        assert_eq!(
            words_from_tokens(tokens(&[("中国", 0, 60), ("人", 60, 90)]), 0.0, 0.9),
            vec![word("中", 0.0, 0.3), word("国", 0.3, 0.6), word("人", 0.6, 0.9)]
        );
    }

    #[test]
    fn chinese_punctuation_sticks_to_the_character_before_it() {
        assert_eq!(
            words_from_tokens(
                tokens(&[("你", 0, 30), ("好", 30, 60), ("！", 60, 90), ("世", 90, 120)]),
                0.0,
                1.2
            ),
            vec![word("你", 0.0, 0.3), word("好！", 0.3, 0.9), word("世", 0.9, 1.2)]
        );
    }

    #[test]
    fn chinese_cues_hold_ten_characters_without_spaces() {
        // Ten characters a second: fast enough that the one-second target
        // does not break the cue first, so the ten-character cap is what
        // cuts it.
        let words: Vec<Word> = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "甲", "乙"]
            .iter()
            .enumerate()
            .map(|(i, text)| word(text, i as f64 * 0.1, (i + 1) as f64 * 0.1))
            .collect();
        assert_cues_eq(
            &words_to_cues(&words),
            &[
                Cue {
                    start: 0.0,
                    end: 1.0,
                    text: "一二三四五六七八九十".to_owned(),
                    words: words[..10].to_vec(),
                },
                Cue {
                    start: 1.0,
                    end: 1.2,
                    text: "甲乙".to_owned(),
                    words: words[10..].to_vec(),
                },
            ],
        );
    }

    #[test]
    fn mixed_chinese_and_english_words_join_with_spaces_only_where_needed() {
        let words = vec![
            word("Hello", 0.0, 0.3),
            word("你", 0.3, 0.45),
            word("好", 0.45, 0.6),
        ];
        assert_eq!(words_to_cues(&words)[0].text, "Hello 你好");
        let words = vec![
            word("你", 0.0, 0.3),
            word("好", 0.3, 0.45),
            word("world", 0.45, 0.75),
        ];
        assert_eq!(words_to_cues(&words)[0].text, "你好 world");
        let words = vec![word("你", 0.0, 0.15), word("好", 0.15, 0.3), word("。", 0.3, 0.4)];
        assert_eq!(words_to_cues(&words)[0].text, "你好。");
    }

    #[test]
    fn a_chinese_sentence_end_breaks_the_cue() {
        let words = vec![
            word("你", 0.0, 0.15),
            word("好", 0.15, 0.3),
            word("。", 0.3, 0.4),
            word("再", 0.4, 0.55),
            word("见", 0.55, 0.7),
        ];
        assert_cues_eq(
            &words_to_cues(&words),
            &[
                Cue {
                    start: 0.0,
                    end: 0.4,
                    text: "你好。".to_owned(),
                    words: words[..3].to_vec(),
                },
                Cue {
                    start: 0.4,
                    end: 0.7,
                    text: "再见".to_owned(),
                    words: words[3..].to_vec(),
                },
            ],
        );
    }

    #[test]
    fn corrections_rewrite_all_four_phrases() {
        let mut words = vec![
            word("mình", 0.0, 0.3),
            word("xe", 0.3, 0.5),
            word("cho", 0.5, 0.7),
            word("mọi", 0.7, 0.9),
            word("người", 0.9, 1.2),
            word("thay", 1.2, 1.4),
            word("thế", 1.4, 1.6),
            word("cấp", 1.6, 1.8),
            word("report", 1.8, 2.1),
            word("tên", 2.1, 2.3),
            word("là", 2.3, 2.5),
            word("sự", 2.5, 2.7),
            word("diện", 2.7, 3.0),
        ];
        assert!(correct_words(&mut words));
        let texts: Vec<&str> = words.iter().map(|w| w.text.as_str()).collect();
        assert_eq!(
            texts,
            vec![
                "mình", "share", "cho", "mọi", "người",
                "thay", "thế", "Capcut",
                "repo", "tên", "là",
                "sĩ", "diện",
            ]
        );
        // Timings untouched: the corrected words keep their slots.
        assert!((words[1].start - 0.3).abs() < 1e-9 && (words[1].end - 0.5).abs() < 1e-9);
        assert!((words[7].start - 1.6).abs() < 1e-9 && (words[7].end - 1.8).abs() < 1e-9);
        assert!((words[8].start - 1.8).abs() < 1e-9 && (words[8].end - 2.1).abs() < 1e-9);
        assert!((words[11].start - 2.5).abs() < 1e-9 && (words[11].end - 2.7).abs() < 1e-9);
    }

    #[test]
    fn corrections_leave_lone_words_alone() {
        // "xe" (a motorbike), "cấp" (a grade), "report" (a report) on their
        // own are real words: only the full phrases are rewritten.
        let mut words = vec![
            word("đi", 0.0, 0.2),
            word("xe", 0.2, 0.4),
            word("máy", 0.4, 0.7),
            word("lên", 0.7, 0.9),
            word("cấp", 0.9, 1.1),
            word("hai", 1.1, 1.3),
            word("đọc", 1.3, 1.5),
            word("report", 1.5, 1.8),
            word("này", 1.8, 2.0),
        ];
        assert!(!correct_words(&mut words));
        let texts: Vec<&str> = words.iter().map(|w| w.text.as_str()).collect();
        assert_eq!(
            texts,
            vec!["đi", "xe", "máy", "lên", "cấp", "hai", "đọc", "report", "này"]
        );
    }

    #[test]
    fn corrections_match_case_insensitively() {
        let mut words = vec![word("Xe", 0.0, 0.2), word("Cho", 0.2, 0.4)];
        assert!(correct_words(&mut words));
        assert_eq!(words[0].text, "share");
        assert_eq!(words[1].text, "cho");
    }

    #[test]
    fn correct_segments_rebuilds_text_only_when_changed() {
        let mut segments = vec![
            Segment {
                start: 0.0,
                end: 2.0,
                text: "mình xe cho mọi người".to_owned(),
                words: vec![
                    word("mình", 0.0, 0.3),
                    word("xe", 0.3, 0.5),
                    word("cho", 0.5, 0.7),
                    word("mọi", 0.7, 0.9),
                    word("người", 0.9, 1.2),
                ],
            },
            Segment {
                start: 2.0,
                end: 3.0,
                text: "đi xe máy".to_owned(),
                words: vec![
                    word("đi", 2.0, 2.2),
                    word("xe", 2.2, 2.5),
                    word("máy", 2.5, 3.0),
                ],
            },
        ];
        correct_segments(&mut segments);
        assert_eq!(segments[0].text, "mình share cho mọi người");
        assert_eq!(segments[0].words[1].text, "share");
        // Untouched: text byte-identical, words unchanged.
        assert_eq!(segments[1].text, "đi xe máy");
        assert_eq!(segments[1].words[1].text, "xe");
    }
}
