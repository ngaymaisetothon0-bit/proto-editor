// SPDX-License-Identifier: AGPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Jareer and Concat contributors

//! The bundled photo stickers: AI-generated transparent PNGs for the
//! Stickers page's photo shelves - batch 1 (Emphasis, Reaction) and
//! batch 2 (Callout, Celebration), plus the animated trial (Animated).
//!
//! The files live beside the code, in `assets/stickers/`, and are baked
//! into the binary with `include_bytes!` - the build ships a single exe,
//! so a loose file would not travel with it. Each file is under 200 KB
//! and the set under 5 MB; the script that produced them
//! (`proto-editor/stickers/cutout.py`) enforces those limits. A sticker
//! becomes a timeline clip the way a library sound does: its bytes are
//! copied into the project's `stickers/` folder on first use and imported
//! into the bin, so the project owns its own copy.

/// Which shelf a sticker sits on, in the Stickers page's language.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum StickerGroup {
    /// Arrows, circles, bursts: marks that point at something.
    Emphasis,
    /// Checks, hearts, thumbs: marks that react to something.
    Reaction,
    /// Bubbles, tags, arrows: marks that annotate something.
    Callout,
    /// Confetti, crowns, trophies: marks that celebrate something.
    Celebration,
    /// A star that blinks, an arrow that bounces: pictures that move,
    /// and loop for as long as their clip runs.
    Animated,
}

/// One bundled sticker: its stable id, its group, and its PNG bytes.
#[derive(Clone, Copy, Debug)]
pub struct Sticker {
    /// The id the shelf and the payload carry; stable for ever.
    pub id: &'static str,
    /// Which group the shelf shows it under.
    pub group: StickerGroup,
    /// The i18n key for the name under its card.
    pub label: &'static str,
    /// The file under `assets/stickers/`, for a human looking for it.
    pub file: &'static str,
    /// The image bytes (a PNG, or a GIF for an animated sticker),
    /// transparent background included.
    pub bytes: &'static [u8],
}

macro_rules! sticker {
    ($id:literal, $group:ident, $label:literal) => {
        Sticker {
            id: $id,
            group: StickerGroup::$group,
            label: $label,
            file: concat!($id, ".png"),
            bytes: include_bytes!(concat!("../assets/stickers/", $id, ".png")),
        }
    };
    // An animated sticker: a GIF whose frames the timeline plays in
    // a loop, so its file ends in .gif rather than .png. (GIF, not
    // WebP: Concat's bundled FFmpeg cannot read animated WebP.)
    ($id:literal, $group:ident, $label:literal, gif) => {
        Sticker {
            id: $id,
            group: StickerGroup::$group,
            label: $label,
            file: concat!($id, ".gif"),
            bytes: include_bytes!(concat!("../assets/stickers/", $id, ".gif")),
        }
    };
}

/// Every bundled sticker, in shelf order.
pub const STICKERS: &[Sticker] = &[
    sticker!("arrow-red", Emphasis, "mediaPane.stickerArrowRed"),
    sticker!("circle", Emphasis, "mediaPane.stickerCircle"),
    sticker!("starburst", Emphasis, "mediaPane.stickerStarburst"),
    sticker!("lightning", Emphasis, "mediaPane.stickerLightning"),
    sticker!("exclaim", Emphasis, "mediaPane.stickerExclaim"),
    sticker!("badge-moi", Emphasis, "mediaPane.stickerBadgeMoi"),
    sticker!("check", Reaction, "mediaPane.stickerCheck"),
    sticker!("x", Reaction, "mediaPane.stickerX"),
    sticker!("heart", Reaction, "mediaPane.stickerHeart"),
    sticker!("thumbs-up", Reaction, "mediaPane.stickerThumbsUp"),
    sticker!("fire", Reaction, "mediaPane.stickerFire"),
    sticker!("lightbulb", Reaction, "mediaPane.stickerLightbulb"),
    sticker!("callout-bubble", Callout, "mediaPane.stickerCalloutBubble"),
    sticker!("callout-tag", Callout, "mediaPane.stickerCalloutTag"),
    sticker!("callout-arrow", Callout, "mediaPane.stickerCalloutArrow"),
    sticker!("callout-underline", Callout, "mediaPane.stickerCalloutUnderline"),
    sticker!("callout-highlight", Callout, "mediaPane.stickerCalloutHighlight"),
    sticker!("callout-pointer", Callout, "mediaPane.stickerCalloutPointer"),
    sticker!("party-confetti", Celebration, "mediaPane.stickerPartyConfetti"),
    sticker!("party-star", Celebration, "mediaPane.stickerPartyStar"),
    sticker!("party-crown", Celebration, "mediaPane.stickerPartyCrown"),
    sticker!("party-trophy", Celebration, "mediaPane.stickerPartyTrophy"),
    sticker!("party-fireworks", Celebration, "mediaPane.stickerPartyFireworks"),
    sticker!("party-balloons", Celebration, "mediaPane.stickerPartyBalloons"),
    sticker!("anim-star", Animated, "mediaPane.stickerAnimStar", gif),
    sticker!("anim-arrow", Animated, "mediaPane.stickerAnimArrow", gif),
    sticker!("anim-heart", Animated, "mediaPane.stickerAnimHeart", gif),
    sticker!("anim-check", Animated, "mediaPane.stickerAnimCheck", gif),
    sticker!("anim-fire", Animated, "mediaPane.stickerAnimFire", gif),
    sticker!("anim-lightning", Animated, "mediaPane.stickerAnimLightning", gif),
];

/// The sticker `id` names, or `None` for one this build does not know.
pub fn by_id(id: &str) -> Option<&'static Sticker> {
    STICKERS.iter().find(|sticker| sticker.id == id)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_sticker_is_a_real_image_and_each_id_is_used_once() {
        let mut ids = std::collections::HashSet::new();
        for sticker in STICKERS {
            assert!(ids.insert(sticker.id), "duplicate id: {}", sticker.id);
            assert!(!sticker.bytes.is_empty(), "{} is empty", sticker.id);
            if sticker.file.ends_with(".gif") {
                assert!(
                    sticker.bytes.starts_with(b"GIF89a")
                        || sticker.bytes.starts_with(b"GIF87a"),
                    "{} is not a GIF",
                    sticker.id
                );
            } else {
                assert_eq!(
                    &sticker.bytes[..8],
                    b"\x89PNG\r\n\x1a\n",
                    "{} is not a PNG",
                    sticker.id
                );
            }
            assert!(
                sticker.file == format!("{}.png", sticker.id)
                    || sticker.file == format!("{}.gif", sticker.id),
                "{} has unexpected file {}",
                sticker.id,
                sticker.file
            );
            assert!(by_id(sticker.id).is_some());
        }
        assert!(by_id("not-a-sticker").is_none());
        assert!(
            STICKERS.iter().any(|s| s.group == StickerGroup::Emphasis),
            "no emphasis sticker"
        );
        assert!(
            STICKERS.iter().any(|s| s.group == StickerGroup::Reaction),
            "no reaction sticker"
        );
        assert!(
            STICKERS.iter().any(|s| s.group == StickerGroup::Callout),
            "no callout sticker"
        );
        assert!(
            STICKERS.iter().any(|s| s.group == StickerGroup::Celebration),
            "no celebration sticker"
        );
        assert!(
            STICKERS.iter().any(|s| s.group == StickerGroup::Animated),
            "no animated sticker"
        );
    }
}
