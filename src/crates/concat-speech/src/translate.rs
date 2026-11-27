// SPDX-License-Identifier: AGPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Jareer and Concat contributors

//! Subtitle translation to Vietnamese, on this machine.
//!
//! A MarianMT model per source language (Helsinki-NLP/opus-mt-en-vi and
//! opus-mt-zh-vi, both Apache 2.0) exported to ONNX, run through ONNX
//! Runtime. The model hears nothing: it takes the text whisper already
//! transcribed and returns Vietnamese text, one segment at a time, so the
//! subtitles keep the source segments' timing. Nothing leaves the machine:
//! the model, the tokenizer and the text all stay local.
//!
//! Two ONNX graphs: an encoder (`encoder_model.onnx`) that reads the
//! English tokens once, and a decoder (`decoder_model.onnx`) that writes
//! the Vietnamese tokens one at a time, greedily - the most likely token
//! at each step, no beam search. Greedy is what the quality measurement
//! used, and for a subtitle it is fast enough: a sentence is a third of
//! a second, a whole video's subtitles ten to twenty.
//!
//! The tokenizer is the model's own SentencePiece, converted to a
//! `tokenizer.json` (Unigram) that a small Viterbi encoder in this file
//! loads - not the `tokenizers` crate, which links a precompiled
//! SentencePiece static library built against the static C runtime and
//! breaks this app's link (`LNK2005` / `LNK1169`: `msvcprt.lib` versus
//! `libcpmt.lib`). The conversion is verified: this encoder reproduces
//! the slow MarianTokenizer's ids exactly on the test sentences (see
//! the unit tests below). Decoding is simpler - a token id is a piece
//! of text, and pieces join with `▁` as a space - so it reads
//! `vocab.json` directly and needs no model file.
//!
//! Brand names are the model's weak spot: it mangles "Concat" into
//! "Conccat", turns "Proto Editor" into "Trình chỉnh sửa", and drops
//! "Capcut" or hallucinates "dòng lệnh" for it. Placeholders do NOT fix
//! this - three rounds of testing showed the model drops, truncates or
//! hallucinates every placeholder style, even a single-token country name
//! (Zimbabwe copied 2/2, Mozambique dropped 0/2, Kyrgyzstan became
//! "faith"). So the fix is after the fact: [`fixup_translation`] repairs
//! the known mistranslations, and only when the source text contains the
//! brand - the source is the evidence, so a repair can never invent a
//! brand that was not said. A name the model drops entirely, with no
//! wrong word left behind, cannot be repaired this way; that is the
//! known v1 limit, written on the function.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Mutex;

use ort::session::Session;
use ort::value::Tensor;

use crate::transcribe::Segment;

/// The token that ends a translation: `</s>`, id 0.
const EOS_TOKEN_ID: i64 = 0;
/// A translation never runs longer than this many tokens, and never
/// longer than twice the source: a subtitle is short, and a runaway
/// decoder would otherwise fill the sheet with repetition.
const MAX_TARGET_TOKENS: usize = 128;

/// Where a translation model lives: `<app data>/translate-models/opus-mt-{source}-{target}/`.
/// The four files the translator reads - `encoder_model.onnx`,
/// `decoder_model.onnx`, `tokenizer.json`, `vocab.json` - are placed
/// there, not downloaded: the ONNX graphs are this project's own export
/// (Hugging Face ships the model as PyTorch, not ONNX), so there is no
/// upstream URL to fetch them from. A download-on-demand for them is a
/// later step, once they are hosted somewhere.
pub fn models_dir(
    dirs: &concat_host::AppDirs,
    source: &str,
    target: &str,
) -> Result<PathBuf, String> {
    let dir = dirs
        .data
        .join("translate-models")
        .join(format!("opus-mt-{source}-{target}"));
    std::fs::create_dir_all(&dir)
        .map_err(|error| format!("could not create {}: {error}", dir.display()))?;
    Ok(dir)
}

/// The pairs a model exists for: English to Vietnamese, and Chinese to
/// Vietnamese. Anything else - Vietnamese to Vietnamese, a target that is
/// not Vietnamese - has no model, so the caller skips translation and
/// keeps the original text.
pub fn supports_translation(source: &str, target: &str) -> bool {
    matches!((source, target), ("en", "vi") | ("zh", "vi"))
}

/// Translates the segments from `source` to `target`, loading the model first.
/// Only "vi" is a target, from English or Chinese: any other pair is
/// refused outright, so a caller cannot silently get untranslated
/// subtitles back. A no-op when the segments are empty.
pub fn translate_segments(
    translator: &Translator,
    dirs: &concat_host::AppDirs,
    segments: &mut [Segment],
    source: &str,
    target: &str,
) -> Result<(), String> {
    if segments.is_empty() {
        return Ok(());
    }
    if !supports_translation(source, target) {
        return Err(format!("translation from {source:?} to {target:?} is not available yet"));
    }
    let dir = models_dir(dirs, source, target)?;
    let model = dir
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("")
        .to_owned();
    translator.load(&dir)?;
    translator.translate_segments(&model, segments)
}

/// The translator: the ONNX sessions, tokenizer and vocabulary for each
/// loaded model, kept loaded between runs and guarded so one translation
/// runs at a time. Built by [`Translator::load`]; a translator that failed
/// to load a model reports the error on every call rather than panicking.
pub struct Translator {
    inner: Mutex<HashMap<String, TranslatorState>>,
}

enum TranslatorState {
    /// Ready to translate.
    Loaded(LoadedTranslator),
    /// Loading failed; the error is what the caller is told.
    Failed(String),
}

struct LoadedTranslator {
    encoder: Session,
    decoder: Session,
    tokenizer: UnigramTokenizer,
    /// Token id to piece of text, for decoding. `vocab.json` inverted.
    vocab: Vec<String>,
    /// The decoder's first token: `<pad>`, the id of the `<pad>` piece
    /// in this model's vocabulary (53684 for en-vi, 65000 for zh-vi).
    decoder_start_token_id: i64,
}

impl Translator {
    /// An idle translator, loading nothing until asked.
    pub fn new() -> Self {
        Self {
            inner: Mutex::new(HashMap::new()),
        }
    }

    /// Loads the model from `dir`, or reports why it cannot. A loaded
    /// model stays loaded; a failed load is remembered, so a second
    /// call reports the same error instead of re-reading the files.
    /// The model is keyed by the directory's name (`opus-mt-en-vi`).
    pub fn load(&self, dir: &Path) -> Result<(), String> {
        let key = dir
            .file_name()
            .and_then(|name| name.to_str())
            .unwrap_or("")
            .to_owned();
        let mut models = self.inner.lock().map_err(|_| "translator lock poisoned".to_owned())?;
        match models.get(&key) {
            Some(TranslatorState::Loaded(_)) => return Ok(()),
            Some(TranslatorState::Failed(error)) => return Err(error.clone()),
            _ => {}
        }
        match load_from(dir) {
            Ok(loaded) => {
                models.insert(key, TranslatorState::Loaded(loaded));
                Ok(())
            }
            Err(error) => {
                let message = error.clone();
                models.insert(key, TranslatorState::Failed(error));
                Err(message)
            }
        }
    }

    /// Translates one text to Vietnamese with the named model. The model,
    /// the tokenizer and the text never leave this machine.
    pub fn translate(&self, model: &str, text: &str) -> Result<String, String> {
        let mut models = self.inner.lock().map_err(|_| "translator lock poisoned".to_owned())?;
        match models.get_mut(model) {
            Some(TranslatorState::Loaded(loaded)) => loaded.translate(text),
            Some(TranslatorState::Failed(error)) => Err(error.clone()),
            _ => Err("translation model not loaded".to_owned()),
        }
    }

    /// Translates every segment's text in place with the named model,
    /// then rebuilds each segment's words from the translated text with
    /// timings taken from the source. See [`translate_segment`] for the
    /// timing rule.
    pub fn translate_segments(&self, model: &str, segments: &mut [Segment]) -> Result<(), String> {
        let mut models = self.inner.lock().map_err(|_| "translator lock poisoned".to_owned())?;
        match models.get_mut(model) {
            Some(TranslatorState::Loaded(loaded)) => {
                for segment in segments.iter_mut() {
                    loaded.translate_segment(segment)?;
                }
                Ok(())
            }
            Some(TranslatorState::Failed(error)) => Err(error.clone()),
            _ => Err("translation model not loaded".to_owned()),
        }
    }
}

impl Default for Translator {
    fn default() -> Self {
        Self::new()
    }
}

/// Loads the four model files from `dir`.
fn load_from(dir: &Path) -> Result<LoadedTranslator, String> {
    let encoder_path = dir.join("encoder_model.onnx");
    let decoder_path = dir.join("decoder_model.onnx");
    let tokenizer_path = dir.join("tokenizer.json");
    let vocab_path = dir.join("vocab.json");
    for path in [&encoder_path, &decoder_path, &tokenizer_path, &vocab_path] {
        if !path.is_file() {
            return Err(format!(
                "translation model file missing: {} - place the {} model there",
                path.display(),
                dir.file_name().and_then(|name| name.to_str()).unwrap_or("translation")
            ));
        }
    }
    let encoder = session_from_file(&encoder_path)?;
    let decoder = session_from_file(&decoder_path)?;
    let tokenizer = UnigramTokenizer::from_file(&tokenizer_path)?;
    let vocab = load_vocab(&vocab_path)?;
    let decoder_start_token_id = vocab
        .iter()
        .position(|piece| piece == "<pad>")
        .map(|id| id as i64)
        .ok_or_else(|| format!("{}: no <pad> in the vocabulary", vocab_path.display()))?;
    Ok(LoadedTranslator {
        encoder,
        decoder,
        tokenizer,
        vocab,
        decoder_start_token_id,
    })
}

/// One ONNX session: the CPU provider, and at most four threads, so a
/// translation leaves cores for the interface - the same clamp whisper
/// uses, for the same reason.
fn session_from_file(path: &Path) -> Result<Session, String> {
    let threads = std::thread::available_parallelism()
        .map(|count| count.get())
        .unwrap_or(1)
        .clamp(1, 4);
    let session = Session::builder()
        .map_err(|error| format!("onnx runtime: {error}"))?
        .with_execution_providers([ort::ep::CPU::default().build()])
        .map_err(|error| format!("onnx runtime: {error}"))?
        .with_intra_threads(threads)
        .map_err(|error| format!("onnx runtime: {error}"))?
        .commit_from_file(path)
        .map_err(|error| format!("could not load {}: {error}", path.display()))?;
    Ok(session)
}

/// `vocab.json` (piece to id) inverted to id to piece.
fn load_vocab(path: &Path) -> Result<Vec<String>, String> {
    let text = std::fs::read_to_string(path)
        .map_err(|error| format!("could not read {}: {error}", path.display()))?;
    let map: std::collections::HashMap<String, u32> = serde_json::from_str(&text)
        .map_err(|error| format!("could not parse {}: {error}", path.display()))?;
    let mut vocab = vec![String::new(); map.len()];
    for (piece, id) in map {
        if let Some(slot) = vocab.get_mut(id as usize) {
            *slot = piece;
        }
    }
    Ok(vocab)
}

/// The model's own SentencePiece tokenizer, in plain Rust.
///
/// The `tokenizer.json` this loads is a Unigram model built from the
/// model's `source.spm` (see the generation script in the
/// translate-test folder): its vocab is a list of `[piece, score]` in
/// id order, and the encoding is Metaspace (spaces become `▁`, a `▁`
/// is prepended) followed by a Viterbi best-path search over the
/// pieces, with `</s>` appended at the end. It reproduces the slow
/// MarianTokenizer's ids exactly on the test sentences (see the unit
/// tests below).
///
/// This is hand-written instead of using the `tokenizers` crate
/// because that crate links a precompiled SentencePiece static library
/// built against the static C runtime, which conflicts with this
/// app's dynamic CRT at link time (`LNK2005` / `LNK1169`:
/// `msvcprt.lib` versus `libcpmt.lib`). A subtitle is a dozen words,
/// so the plain Viterbi below is fast enough; it links no C++ at all.
struct UnigramTokenizer {
    /// Piece and score by id: the vocab list, in id order.
    pieces: Vec<(String, f32)>,
    /// Piece to id, for the Viterbi lookup.
    by_piece: std::collections::HashMap<String, u32>,
    /// Longest piece, in characters: the Viterbi window.
    max_piece_len: usize,
}

/// `<unk>`, id 1: what an unrecognised character becomes.
const UNK_TOKEN_ID: u32 = 1;

impl UnigramTokenizer {
    /// Reads `tokenizer.json`: `model.vocab` is a list of
    /// `[piece, score]` pairs, in id order.
    fn from_file(path: &Path) -> Result<Self, String> {
        let text = std::fs::read_to_string(path)
            .map_err(|error| format!("could not read {}: {error}", path.display()))?;
        let value: serde_json::Value = serde_json::from_str(&text)
            .map_err(|error| format!("could not parse {}: {error}", path.display()))?;
        let vocab = value
            .get("model")
            .and_then(|model| model.get("vocab"))
            .and_then(|vocab| vocab.as_array())
            .ok_or_else(|| format!("{}: no model.vocab list", path.display()))?;
        let mut pieces: Vec<(String, f32)> = Vec::with_capacity(vocab.len());
        let mut by_piece: std::collections::HashMap<String, u32> =
            std::collections::HashMap::with_capacity(vocab.len());
        for (id, entry) in vocab.iter().enumerate() {
            let Some((piece, score)) = entry.as_array().and_then(|pair| {
                let piece = pair.first()?.as_str()?;
                let score = pair.get(1)?.as_f64()? as f32;
                Some((piece, score))
            }) else {
                return Err(format!("{}: bad vocab entry at {id}", path.display()));
            };
            by_piece.insert(piece.to_owned(), id as u32);
            pieces.push((piece.to_owned(), score));
        }
        if pieces.is_empty() {
            return Err(format!("{}: empty vocab", path.display()));
        }
        let max_piece_len = pieces
            .iter()
            .map(|(piece, _)| piece.chars().count())
            .max()
            .unwrap_or(0);
        Ok(Self { pieces, by_piece, max_piece_len })
    }

    /// Tokenizes text to ids, `</s>` (id 0) included:
    /// Metaspace, then the Viterbi best path over the pieces.
    ///
    /// Metaspace replaces each space with `▁` and prepends one, so
    /// the first word starts with `▁` like every other word. No piece
    /// holds a `▁` anywhere but at its start, so the Viterbi over the
    /// whole string respects word boundaries by itself. A character no
    /// piece covers becomes `<unk>` (id 1): the fallback's score sits
    /// far below any real piece's, so it can only win when no piece
    /// matches at that spot.
    ///
    /// The model's normalizer is NFKC, and the text is normalised to
    /// match it before the Metaspace step - but only the part of NFKC
    /// whisper text can carry: full-width ASCII (U+FF01-U+FF5E, the
    /// punctuation and digits Chinese speech writes as ，？！：) folds
    /// to ASCII by subtracting 0xFEE0, and the ideographic space
    /// (U+3000) becomes a space. Everything else NFKC would change -
    /// ligatures, compatibility characters - does not occur in whisper
    /// output, and the characters it leaves alone (。 、 「」) are
    /// pieces in their own right. Without this step a full-width comma
    /// has no piece at all and comes out `<unk>`, which once turned a
    /// Chinese "I love you, China" into "I love you, you are Chinese".
    fn encode(&self, text: &str) -> Vec<u32> {
        let mut spaced = String::with_capacity(text.len() + 1);
        spaced.push('\u{2581}');
        for ch in text.chars() {
            // NFKC, narrow: full-width ASCII folds to ASCII, the
            // ideographic space becomes a space. See the doc above.
            let ch = if ('\u{FF01}'..='\u{FF5E}').contains(&ch) {
                char::from_u32(ch as u32 - 0xFEE0).unwrap_or(ch)
            } else if ch == '\u{3000}' {
                ' '
            } else {
                ch
            };
            if ch == ' ' {
                spaced.push('\u{2581}');
            } else {
                spaced.push(ch);
            }
        }
        let chars: Vec<char> = spaced.chars().collect();
        let n = chars.len();
        // best[j]: the best score of any segmentation of the first j
        // chars. prev[j]: where its last piece starts; prev_id[j]:
        // that piece's id.
        let mut best = vec![f32::NEG_INFINITY; n + 1];
        let mut prev = vec![0usize; n + 1];
        let mut prev_id = vec![0u32; n + 1];
        best[0] = 0.0;
        for i in 0..n {
            if best[i] == f32::NEG_INFINITY {
                continue;
            }
            // Every piece starting at i, up to the longest piece.
            let end = (i + self.max_piece_len).min(n);
            for j in (i + 1)..=end {
                let piece: String = chars[i..j].iter().collect();
                if let Some(&id) = self.by_piece.get(&piece) {
                    let score = best[i] + self.pieces[id as usize].1;
                    if score > best[j] {
                        best[j] = score;
                        prev[j] = i;
                        prev_id[j] = id;
                    }
                }
            }
            // The fallback: one `<unk>` for this character, far below
            // any real piece, so it only wins when no piece matches.
            let unk = best[i] - 1e9;
            if unk > best[i + 1] {
                best[i + 1] = unk;
                prev[i + 1] = i;
                prev_id[i + 1] = UNK_TOKEN_ID;
            }
        }
        // Walk back from the end, collecting the pieces' ids.
        let mut ids = Vec::new();
        let mut j = n;
        while j > 0 {
            ids.push(prev_id[j]);
            j = prev[j];
        }
        ids.reverse();
        ids.push(0);
        ids
    }
}

impl LoadedTranslator {
    /// Translates one text to Vietnamese: encode once, then
    /// greedy-decode until `</s>` or the length cap.
    fn translate(&mut self, text: &str) -> Result<String, String> {
        let source = text.trim();
        if source.is_empty() {
            return Ok(String::new());
        }
        let input_ids = self.encode(source);
        let hidden = self.encode_hidden(&input_ids)?;
        let output_ids = self.decode_greedy(&input_ids, &hidden)?;
        let translated = self.decode_pieces(&output_ids);
        Ok(fixup_translation(source, &translated))
    }

    /// Tokenizes the text. The tokenizer appends `</s>` itself,
    /// so the ids are ready for the encoder.
    fn encode(&self, text: &str) -> Vec<i64> {
        self.tokenizer.encode(text).into_iter().map(i64::from).collect()
    }

    /// The encoder's one pass: the English tokens in, the hidden states
    /// the decoder will read, out.
    fn encode_hidden(&mut self, input_ids: &[i64]) -> Result<Vec<f32>, String> {
        let length = input_ids.len();
        let attention: Vec<i64> = vec![1; length];
        let ids = Tensor::from_array(([1, length], input_ids.to_vec()))
            .map_err(|error| format!("translation encoder input: {error}"))?;
        let mask = Tensor::from_array(([1, length], attention))
            .map_err(|error| format!("translation encoder mask: {error}"))?;
        let inputs: Vec<(std::borrow::Cow<'_, str>, ort::session::SessionInputValue<'_>)> = vec![
            (std::borrow::Cow::Borrowed("input_ids"), ids.into()),
            (std::borrow::Cow::Borrowed("attention_mask"), mask.into()),
        ];
        let answered = self.encoder.run(inputs)
            .map_err(|error| format!("translation encoder: {error}"))?;
        let (shape, data) = answered
            .get("last_hidden_state")
            .ok_or_else(|| "translation encoder: no last_hidden_state".to_owned())?
            .try_extract_tensor::<f32>()
            .map_err(|error| format!("translation encoder output: {error}"))?;
        if shape.len() != 3 || shape[0] != 1 || shape[1] as usize != length {
            return Err(format!(
                "translation encoder: unexpected hidden shape {shape:?} for length {length}"
            ));
        }
        Ok(data.to_vec())
    }

    /// Greedy decoding: the decoder starts from `<pad>` and, at each
    /// step, takes the most likely next token. The whole decoder input
    /// is re-fed every step - no key/value cache - which is O(n^2) in
    /// the output length, but a subtitle is a dozen tokens and the
    /// simplicity is worth more than the time a cache would save. A
    /// cache (`decoder_with_past_model.onnx`) is the later optimisation.
    fn decode_greedy(&mut self, input_ids: &[i64], hidden: &[f32]) -> Result<Vec<i64>, String> {
        let source_len = input_ids.len();
        let hidden_dims = [1, source_len, 512];
        let attention: Vec<i64> = vec![1; source_len];
        // Twice the source, capped: a translation is rarely much longer
        // than what it translates, and the cap bounds a runaway.
        let cap = MAX_TARGET_TOKENS.min(source_len.saturating_mul(2).max(8));
        let mut generated: Vec<i64> = vec![self.decoder_start_token_id];
        loop {
            let decoder_len = generated.len();
            let ids = Tensor::from_array(([1, decoder_len], generated.clone()))
                .map_err(|error| format!("translation decoder input: {error}"))?;
            let states = Tensor::from_array((hidden_dims, hidden.to_vec()))
                .map_err(|error| format!("translation decoder states: {error}"))?;
            let mask = Tensor::from_array(([1, source_len], attention.clone()))
                .map_err(|error| format!("translation decoder mask: {error}"))?;
            let inputs: Vec<(std::borrow::Cow<'_, str>, ort::session::SessionInputValue<'_>)> = vec![
                (std::borrow::Cow::Borrowed("input_ids"), ids.into()),
                (
                    std::borrow::Cow::Borrowed("encoder_hidden_states"),
                    states.into(),
                ),
                (
                    std::borrow::Cow::Borrowed("encoder_attention_mask"),
                    mask.into(),
                ),
            ];
            let answered = self.decoder.run(inputs)
                .map_err(|error| format!("translation decoder: {error}"))?;
            let (shape, data) = answered
                .get("logits")
                .ok_or_else(|| "translation decoder: no logits".to_owned())?
                .try_extract_tensor::<f32>()
                .map_err(|error| format!("translation decoder output: {error}"))?;
            if shape.len() != 3 || shape[0] != 1 || shape[1] as usize != decoder_len {
                return Err(format!(
                    "translation decoder: unexpected logits shape {shape:?} for length {decoder_len}"
                ));
            }
            // The last position's logits: the next token's scores.
            let vocab = shape[2] as usize;
            let last = &data[(decoder_len - 1) * vocab..decoder_len * vocab];
            let (next, _) = last
                .iter()
                .enumerate()
                .max_by(|(_, a), (_, b)| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal))
                .ok_or_else(|| "translation decoder: empty logits".to_owned())?;
            let next = next as i64;
            if next == EOS_TOKEN_ID || generated.len() >= cap {
                break;
            }
            generated.push(next);
        }
        // Without the leading `<pad>`: the tokens that are the text.
        Ok(generated.into_iter().skip(1).collect())
    }

    /// Token ids to text: each id is its piece, pieces join, and `▁`
    /// is a space. Special tokens (`<pad>`, `</s>`, `>>vie<<`) are
    /// skipped - the decoder starts with `<pad>` and ends with `</s>`,
    /// and neither is a word.
    fn decode_pieces(&self, ids: &[i64]) -> String {
        let mut text = String::new();
        for &id in ids {
            if id == self.decoder_start_token_id || id == EOS_TOKEN_ID {
                continue;
            }
            let Some(piece) = self.vocab.get(id as usize) else {
                continue;
            };
            if piece == "<unk>" || piece == ">>vie<<" {
                continue;
            }
            text.push_str(piece);
        }
        // The first `▁` is the sentence's leading space, not a word
        // separator; the rest mark where words begin.
        let text = text.strip_prefix('▁').unwrap_or(&text);
        text.replace('▁', " ")
    }

    /// Translates one segment in place, then rebuilds its words from
    /// the translated text with timings taken from the source.
    ///
    /// The cue count and the cue boundaries stay the source's: the
    /// source cues are cut first, the translated words are shared out
    /// across them in proportion to each cue's source word count, and
    /// within a cue the translated words split the cue's span evenly.
    /// Karaoke still runs - each translated word has its own timing -
    /// but the timing is approximate, because Vietnamese and English
    /// do not put their words in the same places. A segment whose
    /// source has no words keeps its text translated and its words
    /// empty, as before.
    fn translate_segment(&mut self, segment: &mut Segment) -> Result<(), String> {
        let translated = self.translate(&segment.text)?;
        let source_words = segment.words.clone();
        segment.text = translated.clone();
        if source_words.is_empty() {
            segment.words = Vec::new();
            return Ok(());
        }
        let translated_words: Vec<&str> = translated.split_whitespace().collect();
        if translated_words.is_empty() {
            segment.words = Vec::new();
            return Ok(());
        }
        // The source cues, with how many source words each holds.
        let cues = crate::cues::words_to_cues(&source_words);
        let source_total: usize = cues.iter().map(|cue| cue.words.len()).sum();
        if source_total == 0 {
            segment.words = Vec::new();
            return Ok(());
        }
        // Share the translated words across the cues, in proportion to
        // each cue's source words. The last cue takes the remainder, so
        // the total is exact.
        let total = translated_words.len();
        let mut assigned: Vec<usize> = Vec::with_capacity(cues.len());
        let mut given = 0;
        for (index, cue) in cues.iter().enumerate() {
            if index + 1 == cues.len() {
                assigned.push(total - given);
            } else {
                let share = total * cue.words.len() / source_total;
                assigned.push(share);
                given += share;
            }
        }
        // Within a cue, the words split the cue's span evenly.
        let mut words = Vec::with_capacity(total);
        let mut next_word = 0;
        for (cue, &count) in cues.iter().zip(assigned.iter()) {
            if count == 0 {
                continue;
            }
            let span = cue.end - cue.start;
            let each = span / count as f64;
            for i in 0..count {
                let word = translated_words[next_word];
                next_word += 1;
                words.push(crate::transcribe::Word {
                    start: cue.start + each * i as f64,
                    end: cue.start + each * (i as f64 + 1.0),
                    text: word.to_owned(),
                });
            }
        }
        segment.words = words;
        Ok(())
    }
}

/// Repairs the model's known brand-name mistranslations, and only when
/// the source says the brand was there.
///
/// The model mangles the names this video is about: "Concat" comes out
/// "Conccat", "Proto Editor" comes out "Trình chỉnh sửa", and "Capcut"
/// comes out "dòng lệnh" or vanishes. Each repair is gated on the
/// source containing the brand, so it can never invent a brand that was
/// not said - and "dòng lệnh" is only repaired when the source does not
/// also contain "command line", which is what "dòng lệnh" really means.
/// A name the model drops entirely, leaving no wrong word behind, cannot
/// be repaired by replacing text; that is the known v1 limit.
pub fn fixup_translation(source: &str, translated: &str) -> String {
    let mut text = translated.to_owned();
    if source.contains("Proto Editor") {
        text = text.replace("Trình chỉnh sửa", "Proto Editor");
    }
    if source.contains("Concat") {
        text = text.replace("Conccat", "Concat");
    }
    if source.contains("Capcut")
        && !source.to_lowercase().contains("command line")
        && !source.contains("dòng lệnh")
    {
        text = text.replace("dòng lệnh", "Capcut");
    }
    text
}

#[cfg(test)]
mod tests {
    use super::{UnigramTokenizer, fixup_translation};

    /// The seven sentences the generation script verified against the
    /// slow MarianTokenizer: ids must match exactly, `</s>` (0)
    /// included. The tokenizer file comes from
    /// `CONCAT_TRANSLATE_TOKENIZER` (the `tokenizer.json` in the
    /// app-data model dir); without it the test says so and passes.
    #[test]
    fn encode_matches_marian_tokenizer() {
        let Ok(path) = std::env::var("CONCAT_TRANSLATE_TOKENIZER") else {
            eprintln!("CONCAT_TRANSLATE_TOKENIZER not set; nothing to encode");
            return;
        };
        let tokenizer = UnigramTokenizer::from_file(std::path::Path::new(&path))
            .expect("tokenizer.json loads");
        let cases: &[(&str, &[u32])] = &[
            (
                "Hello everyone, today I want to share with you a free app called Proto Editor.",
                &[1247, 1595, 4, 808, 9, 230, 10, 2053, 68, 12, 15, 1541, 11763, 840, 5936, 1690, 12799, 2, 0],
            ),
            (
                "This is a project developed from the repository called Concat.",
                &[251, 32, 15, 4524, 5083, 133, 7, 30106, 840, 312, 11161, 2, 0],
            ),
            (
                "This app can also be called a replacement for Capcut.",
                &[251, 11763, 89, 488, 54, 840, 15, 15347, 43, 7595, 9338, 2, 0],
            ),
            (
                "Proto Editor is a free video editing app for everyone.",
                &[5936, 1690, 12799, 32, 15, 1541, 2223, 27722, 11763, 43, 1595, 2, 0],
            ),
            (
                "Recently I have seen many people sharing editing apps that replace Capcut.",
                &[17679, 9, 61, 1058, 539, 226, 5481, 27722, 11763, 11, 24, 7573, 7595, 9338, 2, 0],
            ),
            (
                "The quick brown fox jumps over the lazy dog.",
                &[100, 3458, 9670, 14682, 4793, 11, 352, 7, 14105, 2735, 2, 0],
            ),
            (
                "Please subscribe and hit the bell icon for more tutorials.",
                &[876, 25693, 19, 1867, 7, 54, 157, 12182, 43, 279, 13881, 4162, 11, 2, 0],
            ),
        ];
        for (text, expected) in cases {
            assert_eq!(tokenizer.encode(text), *expected, "encoding {text:?}");
        }
    }

    /// The Viterbi itself, on a toy vocab: the best path wins, and a
    /// character no piece covers becomes `<unk>`.
    #[test]
    fn encode_toy_vocab_picks_the_best_path() {
        let tokenizer = UnigramTokenizer {
            pieces: vec![
                ("</s>".to_owned(), 0.0),
                ("<unk>".to_owned(), 0.0),
                ("▁a".to_owned(), -1.0),
                ("▁ab".to_owned(), -1.0),
                ("b".to_owned(), -1.0),
                ("▁".to_owned(), -1.0),
            ],
            by_piece: [
                ("</s>".to_owned(), 0),
                ("<unk>".to_owned(), 1),
                ("▁a".to_owned(), 2),
                ("▁ab".to_owned(), 3),
                ("b".to_owned(), 4),
                ("▁".to_owned(), 5),
            ]
            .into_iter()
            .collect(),
            max_piece_len: 3,
        };
        // "▁ab" (-1.0) beats "▁a" + "b" (-2.0).
        assert_eq!(tokenizer.encode("ab"), vec![3, 0]);
        // "~" is in no piece: "▁" (5), `<unk>` (1), then `</s>` (0).
        assert_eq!(tokenizer.encode("~"), vec![5, 1, 0]);
    }

    /// Full-width punctuation folds to ASCII before the Viterbi runs:
    /// a toy vocab with an ASCII comma piece and no full-width comma
    /// must still find the comma, and an ideographic space must
    /// become a space like any other.
    #[test]
    fn encode_normalises_full_width_punctuation() {
        let tokenizer = UnigramTokenizer {
            pieces: vec![
                ("</s>".to_owned(), 0.0),
                ("<unk>".to_owned(), 0.0),
                ("▁".to_owned(), -1.0),
                (",".to_owned(), -1.0),
                ("▁,".to_owned(), -1.0),
            ],
            by_piece: [
                ("</s>".to_owned(), 0),
                ("<unk>".to_owned(), 1),
                ("▁".to_owned(), 2),
                (",".to_owned(), 3),
                ("▁,".to_owned(), 4),
            ]
            .into_iter()
            .collect(),
            max_piece_len: 2,
        };
        // "，" (U+FF0C) folds to ",", so "▁," (4) wins, then `</s>` (0).
        assert_eq!(tokenizer.encode("，"), vec![4, 0]);
        // An ideographic space (U+3000) becomes a space: "▁" + "▁".
        assert_eq!(tokenizer.encode("\u{3000}"), vec![2, 2, 0]);
    }


    #[test]
    fn fixup_repairs_proto_editor() {
        let source = "Proto Editor is a free video editing app for everyone.";
        let translated = "Trình chỉnh sửa là một ứng dụng chỉnh sửa video miễn phí cho mọi người.";
        assert_eq!(
            fixup_translation(source, translated),
            "Proto Editor là một ứng dụng chỉnh sửa video miễn phí cho mọi người."
        );
    }

    #[test]
    fn fixup_repairs_concat_typo() {
        let source = "This is a project developed from the repository called Concat.";
        let translated = "Đây là một dự án được phát triển từ kho được gọi là Conccat.";
        assert_eq!(
            fixup_translation(source, translated),
            "Đây là một dự án được phát triển từ kho được gọi là Concat."
        );
    }

    #[test]
    fn fixup_repairs_capcut_command_line() {
        let source = "This app can also be called a replacement for Capcut.";
        let translated = "Ứng dụng này cũng có thể được gọi là thay thế cho dòng lệnh.";
        assert_eq!(
            fixup_translation(source, translated),
            "Ứng dụng này cũng có thể được gọi là thay thế cho Capcut."
        );
    }

    #[test]
    fn fixup_does_not_repair_without_the_brand() {
        // No "Capcut" in the source: "dòng lệnh" is a real command line
        // here, and must stay.
        let source = "Open the command line and type the command.";
        let translated = "Mở dòng lệnh và nhập lệnh.";
        assert_eq!(fixup_translation(source, translated), translated);
    }

    #[test]
    fn fixup_does_not_repair_proto_editor_without_it() {
        // No "Proto Editor" in the source: "Trình chỉnh sửa" is a
        // genuine editor here, and must stay.
        let source = "This editor is free.";
        let translated = "Trình chỉnh sửa này là miễn phí.";
        assert_eq!(fixup_translation(source, translated), translated);
    }
}
