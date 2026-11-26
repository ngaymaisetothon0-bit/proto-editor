// SPDX-License-Identifier: AGPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Jareer and Concat contributors

//! Link-5 headless check (AutoSub audit, 2026-11-17): does the karaoke
//! highlight move word by word on a REAL rendered frame?
//!
//! Diagnostic test, PC-only: it drives the MCP server headless exactly
//! the way `tests/e2e.rs` does (same Agent harness, copied verbatim),
//! creates a 9:16 project, adds ONE 3-word Vietnamese caption with
//! word starts via `captions_add`, and renders four frames:
//!   0.9 s — before the cue (no text expected)
//!   1.1 s — word 1 "xin" spoken (word 1 gold, word 2 gold as the
//!           important word, word 3 white)
//!   1.6 s — word 2 "chào" spoken (word 1 white, word 2 gold, word 3 white)
//!   2.1 s — word 3 "bạn" spoken (word 1 white, word 2 gold as the
//!           important word, word 3 gold)
//! The cue runs 1.0–2.5 s; word starts 1.0/1.5/2.0 give boundaries
//! 1/3 and 2/3, and "chào" (4 chars) is the longest word, so it is the
//! important one (index 1). The style carries a dark plate
//! (#202020ff) so the multiply-not-replace behaviour is checkable:
//! the plate must stay dark, never turn gold.
//!
//! The test only DRIVES the server and saves the frames: each
//! `preview_frame` PNG arrives as base64, written to
//! `D:\karaoke-check\frame-<label>.b64`, plus the saved project as
//! `project.json` (for the karaoke filter params). Pixel analysis
//! (which word is gold when, plate stays dark) happens off the PC,
//! in Python, from those files. This test asserts the flow works;
//! the verdict lives in the analysis, not here.

use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, Command, Stdio};
use std::sync::mpsc;
use std::time::Duration;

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
            .recv_timeout(Duration::from_secs(120))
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
fn karaoke_highlight_moves_word_by_word_headless() {
    let home = PathBuf::from(r"D:\karaoke-check");
    fs::create_dir_all(&home).expect("the check folder exists");
    let mut agent = Agent::spawn(&home, "headless", &[]);

    let (_, welcome) = agent.ask(
        "initialize",
        json!({
            "protocolVersion": "2025-06-18",
            "capabilities": {},
            "clientInfo": { "name": "karaoke-link5", "version": "1" },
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
            "name": "Karaoke Check",
            "video": { "width": 540, "height": 960, "rateNum": 30, "rateDen": 1 },
        }),
    );
    assert_eq!(created["structuredContent"]["project"]["name"], "Karaoke Check");
    let path = home.join("Karaoke Check").to_string_lossy().into_owned();

    let captioned = agent.tool(
        "captions_add",
        json!({
            "path": path,
            "captions": [
                {
                    "start": 1.0, "end": 2.5, "text": "xin chào bạn",
                    "words": [
                        { "start": 1.0, "text": "xin" },
                        { "start": 1.5, "text": "chào" },
                        { "start": 2.0, "text": "bạn" },
                    ],
                },
            ],
            "style": {
                "fontFamily": "Hanken Grotesk",
                "fontSize": 0.04,
                "fontWeight": 600,
                "background": "#202020ff",
            },
        }),
    );
    assert_eq!(captioned["structuredContent"]["canUndo"], true);

    let read = agent.tool("timeline_read", json!({ "path": path }));
    let clips = read["structuredContent"]["timeline"]["clips"]
        .as_array()
        .expect("clips")
        .clone();
    assert_eq!(clips.len(), 1, "{read}");
    assert_eq!(clips[0]["text"], "xin chào bạn");

    agent.tool("project_save", json!({ "path": path }));
    let saved_path = Path::new(&path).join("concat.json");
    let saved = fs::read_to_string(&saved_path).expect("saved");
    assert!(saved.contains("concat.karaoke-highlight"), "the karaoke filter is on the clip");
    fs::copy(&saved_path, home.join("project.json")).expect("the project copy");

    // Four frames: before the cue, then one per spoken word.
    for (label, time) in [("09-before", 0.9), ("11-word1", 1.1), ("16-word2", 1.6), ("21-word3", 2.1)] {
        let frame = agent.tool("preview_frame", json!({ "path": path, "time": time }));
        let image = &frame["content"][0];
        assert_eq!(image["type"], "image", "{frame}");
        assert_eq!(image["mimeType"], "image/png", "{frame}");
        let data = image["data"]
            .as_str()
            .expect("base64 PNG")
            .to_owned();
        assert!(data.starts_with("iVBORw0KGgo"), "a PNG");
        assert_eq!(frame["structuredContent"]["width"], 540, "540 wide");
        assert_eq!(frame["structuredContent"]["height"], 960, "960 high");
        fs::write(home.join(format!("frame-{label}.b64")), &data)
            .expect("the frame file");
        println!("frame {label} at {time}s: {}x{} PNG, {} base64 chars",
            frame["structuredContent"]["width"],
            frame["structuredContent"]["height"],
            data.len());
    }

    agent.end();
}
