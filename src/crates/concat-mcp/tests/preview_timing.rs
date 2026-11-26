// SPDX-License-Identifier: AGPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Jareer and Concat contributors

//! Round-2 timing for the 2026-11-20 apply freeze: how long does ONE
//! preview frame cost with 44 karaoke captions on the timeline?
//!
//! Diagnostic test, PC-only, ignored: it drives the MCP server headless
//! exactly the way `tests/karaoke_link5.rs` does, creates a 1920x1080
//! project, adds 44 karaoke captions in one `captions_add`, and times
//! four `preview_frame` calls at full size:
//!   cold 1.1 s - the first render: paints all 44 titles, builds the plan
//!   warm 1.1 s - the same instant again: plan and PNGs cached
//!   warm 30.5 s - a later cue: another instant, still warm
//!   warm 1.1 s - back to the first instant
//! The test prints the four times and asserts the flow works; the verdict
//! lives in the numbers, not here. A slow cold frame with fast warm ones
//! says the cost is one-time (painting + plan); slow warm ones say the
//! cost is per frame (decode + composite).
//!
//! With a video: set CONCAT_TIMING_VIDEO to an absolute path (Tai's 47 s
//! clip, on the PC) and the test imports it onto the timeline first, so
//! the video decode leg is exercised too. Without it the project has
//! titles only, and the test says so.
//!
//! The server answers each call within 600 s: a frame that reproduces the
//! freeze may take minutes, and that itself is the finding.
//!
//! Run on the PC with:
//!   cargo test -p concat-mcp --test preview_timing -- --ignored --nocapture
//! The server's PREVIEW_TIMING lines (plan vs sources per frame) come
//! through on stderr alongside the printed times.

use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, Command, Stdio};
use std::sync::mpsc;
use std::time::{Duration, Instant};

use serde_json::{Value, json};

/// The server process and its two pipes (verbatim from tests/e2e.rs).
struct Agent {
    child: Child,
    input: ChildStdin,
    lines: mpsc::Receiver<Value>,
    next: i64,
}

impl Agent {
    /// The MCP server with a scratch folder for a home, so it reads and
    /// writes nowhere real.
    fn spawn(home: &Path, mode: &str, extra: &[(&str, String)]) -> Agent {
        let mut command = Command::new(env!("CARGO_BIN_EXE_concat-mcp"));
        command
            .arg(mode)
            .env("HOME", home)
            .env("USERPROFILE", home)
            .env("APPDATA", home.join("AppData"))
            .env("LOCALAPPDATA", home.join("LocalAppData"))
            .env("XDG_CONFIG_HOME", home.join(".config"))
            .env("XDG_DATA_HOME", home.join(".local/share"))
            .env_remove("CONCAT_API_ADDRESS")
            .env_remove("CONCAT_API_TOKEN")
            .env_remove("CONCAT_MCP_ROOTS")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::inherit());
        for (key, value) in extra {
            command.env(key, value);
        }
        let mut child = command.spawn().expect("the MCP server starts");
        let input = child.stdin.take().expect("stdin");
        let output: ChildStdout = child.stdout.take().expect("stdout");
        let (send, lines) = mpsc::channel();
        std::thread::spawn(move || {
            for line in BufReader::new(output).lines() {
                let Ok(line) = line else { return };
                let value: Value = serde_json::from_str(&line)
                    .unwrap_or_else(|_| panic!("stdout carries only JSON-RPC: {line:?}"));
                if send.send(value).is_err() {
                    return;
                }
            }
        });
        Agent {
            child,
            input,
            lines,
            next: 1,
        }
    }

    fn send(&mut self, message: &Value) {
        writeln!(self.input, "{message}").expect("writes");
        self.input.flush().expect("flushes");
    }

    fn line(&self) -> Value {
        self.lines
            .recv_timeout(Duration::from_secs(600))
            .expect("the server answers")
    }

    /// A request, and every line up to its answer: the notifications on
    /// the way, then the answer.
    fn ask(&mut self, method: &str, params: Value) -> (Vec<Value>, Value) {
        let id = self.next;
        self.next += 1;
        self.send(&json!({ "jsonrpc": "2.0", "id": id, "method": method, "params": params }));
        let mut notes = Vec::new();
        loop {
            let line = self.line();
            if line.get("id") == Some(&json!(id)) {
                return (notes, line);
            }
            notes.push(line);
        }
    }

    /// A tool's result: its structured content when it has some, its text
    /// otherwise. Fails on a protocol error.
    fn tool(&mut self, name: &str, arguments: Value) -> Value {
        let (_, reply) = self.ask(
            "tools/call",
            json!({ "name": name, "arguments": arguments }),
        );
        let result = reply
            .get("result")
            .unwrap_or_else(|| panic!("{name}: {reply}"))
            .clone();
        assert_eq!(result["isError"], false, "{name}: {result}");
        result
    }

    /// Closes the server's input and waits for it to go.
    fn end(mut self) {
        drop(self.input);
        for _ in 0..200 {
            if let Ok(Some(status)) = self.child.try_wait() {
                assert!(status.success(), "{status}");
                return;
            }
            std::thread::sleep(Duration::from_millis(50));
        }
        let _ = self.child.kill();
        panic!("the server did not exit when its input closed");
    }
}

#[test]
#[ignore]
fn preview_frame_with_44_karaoke_titles_is_timed() {
    let home = PathBuf::from(r"D:\preview-timing");
    fs::create_dir_all(&home).expect("the check folder exists");
    let mut agent = Agent::spawn(&home, "headless", &[]);

    let (_, welcome) = agent.ask(
        "initialize",
        json!({
            "protocolVersion": "2025-06-18",
            "capabilities": {},
            "clientInfo": { "name": "preview-timing", "version": "1" },
        }),
    );
    assert_eq!(welcome["result"]["serverInfo"]["name"], "concat");
    agent.send(&json!({ "jsonrpc": "2.0", "method": "notifications/initialized" }));

    let version = agent.tool("concat_version", json!({}));
    assert_eq!(version["structuredContent"]["mcp"]["mode"], "headless");

    let created = agent.tool(
        "project_create",
        json!({
            "location": home.to_string_lossy(),
            "name": "Timing Check",
            "video": { "width": 1920, "height": 1080, "rateNum": 30, "rateDen": 1 },
        }),
    );
    assert_eq!(created["structuredContent"]["project"]["name"], "Timing Check");
    let path = home.join("Timing Check").to_string_lossy().into_owned();

    // The video leg, when a clip is named: the decode is half the question,
    // and a titles-only project cannot ask it.
    let mut with_video = false;
    if let Ok(video) = std::env::var("CONCAT_TIMING_VIDEO") {
        if Path::new(&video).is_file() {
            let imported = agent.tool("media_import", json!({ "path": path, "file": video }));
            let media_id = imported["structuredContent"]["createdId"]
                .as_str()
                .expect("the import mints a media id")
                .to_owned();
            let read = agent.tool("timeline_read", json!({ "path": path }));
            let track_id = read["structuredContent"]["timeline"]["tracks"][0]["id"]
                .as_str()
                .expect("a lane id")
                .to_owned();
            agent.tool(
                "clip_add",
                json!({ "path": path, "mediaId": media_id, "trackId": track_id, "start": 0.0 }),
            );
            with_video = true;
        } else {
            eprintln!("CONCAT_TIMING_VIDEO is set but not a file: {video}; titles only");
        }
    } else {
        eprintln!("CONCAT_TIMING_VIDEO not set; titles only, no video decode leg");
    }

    // 44 cues, one call, the same shape `apply_cues` builds: three words
    // each, a karaoke filter over them, Pop keys aside (those are
    // microseconds; the paint and the plan are the question).
    let mut captions = Vec::new();
    for cue in 0..44 {
        let start = 0.5 + cue as f64 * 1.05;
        captions.push(json!({
            "start": start,
            "end": start + 0.95,
            "text": format!("cue {cue} words here"),
            "words": [
                { "start": start, "text": format!("cue {cue}") },
                { "start": start + 0.3, "text": "words" },
                { "start": start + 0.6, "text": "here" },
            ],
        }));
    }
    let captioned = agent.tool(
        "captions_add",
        json!({
            "path": path,
            "captions": captions,
            "style": {
                "fontFamily": "Hanken Grotesk",
                "fontSize": 0.04,
                "fontWeight": 600,
                "background": "#202020ff",
            },
            "offsetY": 0.35,
        }),
    );
    assert_eq!(captioned["structuredContent"]["canUndo"], true);

    let read = agent.tool("timeline_read", json!({ "path": path }));
    let clips = read["structuredContent"]["timeline"]["clips"]
        .as_array()
        .expect("clips")
        .clone();
    let texts = clips
        .iter()
        .filter(|clip| clip.get("text").is_some())
        .count();
    assert_eq!(texts, 44, "all cues landed as text clips: {read}");
    agent.tool("project_save", json!({ "path": path }));
    let saved = fs::read_to_string(Path::new(&path).join("concat.json")).expect("saved");
    assert!(
        saved.contains("concat.karaoke-highlight"),
        "the karaoke filter is on the clips"
    );

    let mut times = Vec::new();
    for (label, time) in [
        ("cold-1.1", 1.1),
        ("warm-1.1", 1.1),
        ("warm-30.5", 30.5),
        ("warm-1.1-again", 1.1),
    ] {
        let started = Instant::now();
        let frame = agent.tool(
            "preview_frame",
            json!({ "path": path, "time": time, "width": 1920, "height": 1080 }),
        );
        let took = started.elapsed();
        assert_eq!(
            frame["structuredContent"]["width"].as_u64(),
            Some(1920),
            "{frame}"
        );
        eprintln!("preview_timing {label} at {time}s: {took:?}");
        times.push(took);
    }
    eprintln!(
        "preview_timing summary (video: {with_video}): cold={:?} warm-same={:?} warm-later={:?} warm-again={:?}",
        times[0], times[1], times[2], times[3]
    );
    agent.end();
}
