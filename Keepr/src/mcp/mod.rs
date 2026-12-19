mod tools;

use std::io::{BufRead, Write};

use anyhow::Result;
use serde_json::{Value, json};

use crate::control::Control;

/// Supported protocol versions, the preferred one first.
const VERSIONS: [&str; 4] = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"];

/// A JSON-RPC error with its code and message.
struct Failure(i32, String);

/// Answers one JSON-RPC message per line until the input ends.
pub fn serve(input: impl BufRead, mut output: impl Write, control: &Control) -> Result<()> {
    for line in input.lines() {
        if let Some(answer) = answer(&line?, control) {
            writeln!(output, "{answer}")?;
            output.flush()?;
        }
    }
    Ok(())
}

/// Notifications have no ID and get no answer.
fn answer(line: &str, control: &Control) -> Option<Value> {
    let message: Value = match serde_json::from_str(line) {
        Ok(message) => message,
        Err(error) => return Some(failed(&Value::Null, &Failure(-32700, error.to_string()))),
    };
    let Some(method) = message["method"].as_str() else {
        return Some(failed(
            &Value::Null,
            &Failure(-32600, "Invalid request".into()),
        ));
    };
    let id = message.get("id")?;
    Some(match handle(method, &message["params"], control) {
        Ok(result) => json!({"jsonrpc": "2.0", "id": id, "result": result}),
        Err(failure) => failed(id, &failure),
    })
}

fn failed(id: &Value, Failure(code, message): &Failure) -> Value {
    json!({"jsonrpc": "2.0", "id": id, "error": {"code": code, "message": message}})
}

fn handle(method: &str, params: &Value, control: &Control) -> Result<Value, Failure> {
    match method {
        "initialize" => Ok(introduction(params)),
        "ping" => Ok(json!({})),
        "tools/list" => Ok(json!({"tools": tools::list()})),
        "tools/call" => tools::call(params, control),
        _ => Err(Failure(-32601, format!("Unknown method: {method}"))),
    }
}

fn introduction(params: &Value) -> Value {
    let wanted = params["protocolVersion"].as_str().unwrap_or_default();
    let version = if VERSIONS.contains(&wanted) {
        wanted
    } else {
        VERSIONS[0]
    };
    json!({
        "protocolVersion": version,
        "capabilities": {"tools": {}},
        "serverInfo": {"name": "HyprKeepr", "version": env!("CARGO_PKG_VERSION")},
    })
}
