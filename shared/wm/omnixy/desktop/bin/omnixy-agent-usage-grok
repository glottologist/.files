#!/usr/bin/env python3
"""Local token history and CodexBar account data for the Omnixy agents panel.

The installed entry point selects the provider. Antigravity reads agy generation
metadata, while OpenRouter and Ollama Cloud count their assistant turns in Pi
session logs. Account balances and limit windows come from CodexBar.

Local stats come from the Grok CLI's home directory:

- sessions/<project>/prompt_history.jsonl: one line per prompt with a
  timestamp and session id. Prompts, sessions and active days come from here.
- sessions/<project>/<session>/summary.json: the model a session runs on.
- logs/unified.jsonl: one shell.turn.inference_done line per model turn with
  prompt, cached-prompt and completion token counts. This is the only place
  the CLI records tokens, and it holds only what the current log file covers,
  so token figures span days rather than the CLI's lifetime.

Limits come from CodexBar's grok provider, which needs a signed-in grok.com
browser session or a reachable Grok RPC. When it cannot answer, the panel
shows the local stats and CodexBar's own explanation, the same way the Claude
collector reports a lapsed sign-in.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import sqlite3
import subprocess
import sys
import tempfile
import time
from contextlib import closing
from pathlib import Path
from typing import Any

PROVIDER_NAMES = {"grok": "Grok", "antigravity": "Gemini / agy", "openrouter": "OpenRouter", "ollama": "Ollama Cloud"}
ENTRYPOINT = Path(sys.argv[0]).name.removeprefix("omnixy-agent-usage-")
AGENT_ID = ENTRYPOINT if ENTRYPOINT in PROVIDER_NAMES else "grok"
AGENT_NAME = PROVIDER_NAMES[AGENT_ID]
CODEXBAR_BIN = os.environ.get("CODEXBAR_BIN") or "@codexbar@"
CODEXBAR_TIMEOUT_SECONDS = 45
PROBE_MIN_INTERVAL_SECONDS = 15
AUTH_HELP = "Sign in to grok.com in the browser, or run `grok login`, so CodexBar can read the rate limits."


def grok_home() -> Path:
  return Path(os.path.expandvars(os.path.expanduser(os.environ.get("GROK_HOME") or "~/.grok")))


def cache_root() -> Path:
  root = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "omnixy" / "agent-usage"
  root.mkdir(parents=True, exist_ok=True)
  return root


def date_string(value: dt.date) -> str:
  return value.strftime("%Y-%m-%d")


def recent_date_strings() -> list[str]:
  today = dt.datetime.now().date()
  return [date_string(today - dt.timedelta(days=offset)) for offset in range(6, -1, -1)]


def local_date_from_timestamp(raw: Any) -> str | None:
  try:
    parsed = dt.datetime.fromisoformat(str(raw).strip().replace("Z", "+00:00"))
  except Exception:
    return None
  if parsed.tzinfo is not None:
    parsed = parsed.astimezone()
  return date_string(parsed.date())


def number(value: Any) -> int:
  try:
    n = float(value or 0)
    return round(n) if n == n else 0
  except Exception:
    return 0


def empty_bucket() -> dict[str, int]:
  return {
    "inputTokens": 0,
    "outputTokens": 0,
    "cacheReadInputTokens": 0,
    "cacheCreationInputTokens": 0,
  }


def read_json_lines(path: Path):
  try:
    with path.open("r", encoding="utf-8", errors="replace") as handle:
      for line in handle:
        line = line.strip()
        if not line:
          continue
        try:
          yield json.loads(line)
        except Exception:
          continue
  except Exception as exc:
    print(f"Ignoring unreadable Grok file {path}: {exc}", file=sys.stderr)


# ---------------------------------------------------------------- local scan


def session_models(sessions_dir: Path) -> dict[str, str]:
  models: dict[str, str] = {}
  for summary in sessions_dir.glob("*/*/summary.json"):
    try:
      data = json.loads(summary.read_text(encoding="utf-8"))
    except Exception:
      continue
    model = str(data.get("current_model_id") or "")
    if model:
      models[summary.parent.name] = model
  return models


def scan_local(home: Path) -> dict[str, Any]:
  today = date_string(dt.datetime.now().date())
  recent_dates = recent_date_strings()
  recent = {day: {"date": day, "messageCount": 0} for day in recent_dates}
  sessions_dir = home / "sessions"

  sessions: set[str] = set()
  active_days: set[str] = set()
  today_sessions: set[str] = set()
  prompts = 0
  today_prompts = 0

  for history in sessions_dir.glob("*/prompt_history.jsonl"):
    for entry in read_json_lines(history):
      day = local_date_from_timestamp(entry.get("timestamp"))
      if day is None:
        continue
      session = str(entry.get("session_id") or history.parent.name)
      prompts += 1
      sessions.add(session)
      active_days.add(day)
      if day == today:
        today_prompts += 1
        today_sessions.add(session)

  # A session directory without prompt history still counts as a session.
  for session_dir in sessions_dir.glob("*/*/"):
    if (session_dir / "summary.json").exists():
      sessions.add(session_dir.name)

  models = session_models(sessions_dir)
  usage_by_model: dict[str, dict[str, int]] = {}
  today_tokens: dict[str, int] = {}
  today_token_total = 0

  for entry in read_json_lines(home / "logs" / "unified.jsonl"):
    if entry.get("msg") != "shell.turn.inference_done":
      continue
    ctx = entry.get("ctx") if isinstance(entry.get("ctx"), dict) else {}
    prompt_tokens = number(ctx.get("prompt_tokens"))
    cached = min(number(ctx.get("cached_prompt_tokens")), prompt_tokens)
    output = number(ctx.get("completion_tokens"))
    total = prompt_tokens + output
    if total <= 0:
      continue
    day = local_date_from_timestamp(entry.get("ts"))
    if day is None:
      continue
    model = models.get(str(entry.get("sid") or ""), AGENT_ID)

    bucket = usage_by_model.setdefault(model, empty_bucket())
    bucket["inputTokens"] += prompt_tokens - cached
    bucket["cacheReadInputTokens"] += cached
    bucket["outputTokens"] += output
    active_days.add(day)

    if day in recent:
      # recentDays.messageCount is a token total; the panel scales its
      # weekly chart by it.
      recent[day]["messageCount"] += total
    if day == today:
      today_token_total += total
      today_tokens[model] = today_tokens.get(model, 0) + total

  return {
    "todayPrompts": today_prompts,
    "todaySessions": len(today_sessions),
    "todayTotalTokens": today_token_total,
    "todayTokensByModel": today_tokens,
    "recentDays": [recent[day] for day in recent_dates],
    "modelUsage": usage_by_model,
    "totalPrompts": prompts,
    "totalSessions": len(sessions),
    "activeDays": len(active_days),
    "activeDates": sorted(active_days),
  }


def pi_token_rows(provider: str):
  providers = {"openrouter", "openrouter-picks"} if provider == "openrouter" else {"ollama-cloud"}
  marker = b"openrouter" if provider == "openrouter" else b"ollama-cloud"
  agent_dir = Path(os.environ.get("PI_CODING_AGENT_DIR") or Path.home() / ".pi/agent")
  for path in (agent_dir / "sessions").rglob("*.jsonl"):
    try:
      with path.open("rb") as lines:
        for line in lines:
          if marker not in line:
            continue
          try:
            entry = json.loads(line)
          except (ValueError, UnicodeError):
            continue
          msg = entry.get("message") if isinstance(entry, dict) else None
          if not isinstance(msg, dict) or msg.get("role") != "assistant":
            continue
          if not isinstance(msg.get("provider"), str) or msg["provider"] not in providers:
            continue
          usage = msg.get("usage")
          if not isinstance(usage, dict):
            continue
          tokens = tuple(max(0, number(usage.get(k))) for k in ("input", "output", "cacheRead", "cacheWrite"))
          yield path.stem, entry.get("id"), local_date_from_timestamp(entry.get("timestamp")), msg.get("model"), tokens
    except OSError as exc:
      print(f"Cannot read Pi session: {exc}", file=sys.stderr)


def proto_fields(blob, wanted):
  """Read just the requested scalar and nested fields in agy's protobuf metadata."""
  data = memoryview(blob)
  pos = 0

  def varint():
    nonlocal pos
    value = 0
    for shift in range(0, 64, 7):
      if pos >= len(data):
        break
      byte = data[pos]
      pos += 1
      value |= (byte & 127) << shift
      if byte < 128:
        return value
    raise ValueError("invalid varint")

  result = {}
  while pos < len(data):
    key = varint()
    field, wire = divmod(key, 8)
    if wire == 0:
      value = varint()
    elif wire in (1, 2, 5):
      size = varint() if wire == 2 else (8 if wire == 1 else 4)
      if size > len(data) - pos:
        raise ValueError("truncated metadata")
      value = data[pos:pos + size]
      pos += size
    else:
      raise ValueError("unsupported wire type")
    if field in wanted:
      result[field] = value
  return result


def proto_text(value):
  if not isinstance(value, memoryview) or len(value) > 256:
    return ""
  text = bytes(value).decode("utf-8", errors="replace")
  return text if text.isprintable() else ""


def agy_timestamp(fields, key):
  timestamp = proto_fields(fields.get(key, b""), {1}).get(1)
  if isinstance(timestamp, int) and timestamp > 0:
    return date_string(dt.datetime.fromtimestamp(timestamp).date())
  return None


def agy_token_rows():
  for path in Path.home().glob(".gemini*/antigravity-cli/conversations/*.db"):
    try:
      with closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True, timeout=1)) as db:
        dates = {}
        for metadata, in db.execute("SELECT metadata FROM steps WHERE metadata IS NOT NULL"):
          try:
            fields = proto_fields(metadata, {1, 9})
            response = proto_text(proto_fields(fields.get(9, b""), {11}).get(11))
            if response and response not in dates:
              dates[response] = agy_timestamp(fields, 1)
          except (ValueError, TypeError, OSError, OverflowError):
            continue
        for idx, blob in db.execute("SELECT idx, data FROM gen_metadata"):
          try:
            envelope = proto_fields(blob, {1})
            gen = proto_fields(envelope.get(1, b""), {4, 9, 19, 21})
            usage = proto_fields(gen.get(4, b""), {2, 3, 4, 5, 11})
            tokens = tuple(usage.get(k, 0) for k in (2, 3, 5, 4))
            if not all(isinstance(n, int) for n in tokens):
              continue
            response = proto_text(usage.get(11))
            day = dates.get(response) or agy_timestamp(proto_fields(gen.get(9, b""), {4}), 4)
            model = proto_text(gen.get(21)) or proto_text(gen.get(19))
            yield path.stem, response or idx, day, model, tokens
          except (ValueError, TypeError, OSError, OverflowError):
            continue
    except sqlite3.Error as exc:
      print(f"Cannot read agy conversation metadata: {exc}", file=sys.stderr)


def provider_stats(provider, limits_only, force):
  today = recent_date_strings()[-1]
  cache = cache_root() / f"{provider}-history.json"
  cached = read_fresh_json(cache, 86400 if limits_only else 300) if not force else None
  if isinstance(cached, dict) and cached.get("date") == today and isinstance(cached.get("stats"), dict):
    return cached["stats"]
  models, today_models = {}, {}
  recent = dict.fromkeys(recent_date_strings(), 0)
  sessions, today_sessions, days, seen = set(), set(), set(), set()
  rows = agy_token_rows() if provider == "antigravity" else pi_token_rows(provider)
  for session, entry, day, model, counts in rows:
    total = sum(counts)
    key = (session, entry if isinstance(entry, (str, int)) else None)
    if not total or key in seen:
      continue
    if key[1] is not None:
      seen.add(key)
    model = model if isinstance(model, str) and model else PROVIDER_NAMES[provider]
    bucket = models.setdefault(model, empty_bucket())
    for name, count in zip(bucket, counts):
      bucket[name] += count
    sessions.add(session)
    if day:
      days.add(day)
    if day in recent:
      recent[day] += total
    if day == today:
      today_sessions.add(session)
      today_models[model] = today_models.get(model, 0) + total
  stats = {
    "hasPromptStats": False, "totalSessions": len(sessions), "todaySessions": len(today_sessions),
    "activeDays": len(days), "activeDates": sorted(days), "modelUsage": models,
    "todayTokensByModel": today_models, "todayTotalTokens": recent[today],
    "recentDays": [{"date": day, "messageCount": total} for day, total in recent.items()],
  }
  write_json(cache, {"date": today, "stats": stats})
  return stats


# -------------------------------------------------------------------- limits


def read_fresh_json(path: Path, max_age_seconds: float) -> dict[str, Any] | None:
  if max_age_seconds <= 0 or not path.exists():
    return None
  try:
    if time.time() - path.stat().st_mtime <= max_age_seconds:
      return json.loads(path.read_text(encoding="utf-8"))
  except Exception:
    return None
  return None


def write_json(path: Path, payload: dict[str, Any]) -> None:
  handle_fd, tmp_name = tempfile.mkstemp(dir=path.parent, prefix=path.name + ".", suffix=".tmp")
  tmp = Path(tmp_name)
  try:
    with os.fdopen(handle_fd, "w", encoding="utf-8") as handle:
      handle.write(json.dumps(payload, separators=(",", ":"), sort_keys=True) + "\n")
    tmp.chmod(0o644)
    tmp.replace(path)
  finally:
    if tmp.exists():
      tmp.unlink()


def window_label(window: dict[str, Any], fallback: str) -> str:
  minutes = number(window.get("windowMinutes"))
  if minutes <= 0:
    return fallback
  if minutes % 1440 == 0:
    days = minutes // 1440
    return f"Weekly ({days}-day)" if days == 7 else f"{fallback} ({days}-day)"
  if minutes % 60 == 0:
    return f"Session ({minutes // 60}-hour)"
  return f"{fallback} ({minutes}-minute)"


def limits_from_entry(entry: dict[str, Any]) -> list[dict[str, Any]]:
  usage = entry.get("usage") if isinstance(entry.get("usage"), dict) else {}
  limits: list[dict[str, Any]] = []

  def add(window: Any, fallback: str, title: str = "") -> None:
    if not isinstance(window, dict):
      return
    percent = window.get("usedPercent")
    if percent is None:
      return
    try:
      used = float(percent)
    except Exception:
      return
    # The panel reads percent as a fraction (its alarm fires at 0.9);
    # CodexBar reports 0-100.
    limit = {
      "label": window_label(window, fallback),
      "percent": round(max(0.0, min(1.0, used / 100.0)), 4),
      "resetsAt": str(window.get("resetsAt") or ""),
    }
    if title:
      limit["title"] = title
    limits.append(limit)

  # Grok's one window carries a reset time but no length. The Grok CLI's own
  # usage screen calls it the weekly limit, so the fallback does too.
  add(usage.get("primary"), {"grok": "Weekly", "ollama": "Session"}.get(AGENT_ID, "Limit"))
  add(usage.get("secondary"), "Weekly" if AGENT_ID != "antigravity" else "Limit")
  add(usage.get("tertiary"), "Limit")
  extra = usage.get("extraRateWindows")
  if isinstance(extra, list):
    for scoped in extra:
      if isinstance(scoped, dict):
        add(scoped.get("window"), "Limit", str(scoped.get("title") or ""))
  return limits


def probe_limits() -> dict[str, Any]:
  env = None
  key_name = {"openrouter": "OPENROUTER_API_KEY", "ollama": "OLLAMA_API_KEY"}.get(AGENT_ID)
  if key_name and not os.environ.get(key_name):
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    try:
      key = (config / "omnixy/agents" / (AGENT_ID + ".key")).read_text().strip()
    except OSError:
      key = ""
    if key:
      env = {**os.environ, key_name: key}
  command = [CODEXBAR_BIN, "usage", "--provider", AGENT_ID, "--json", "--no-color"]
  try:
    completed = subprocess.run(
      command, env=env, capture_output=True, text=True, timeout=CODEXBAR_TIMEOUT_SECONDS, check=False
    )
  except FileNotFoundError:
    return {"ok": False, "helpText": "CodexBar is unavailable."}
  except subprocess.TimeoutExpired:
    return {"ok": False, "helpText": "CodexBar did not answer in time.", "transport": True}

  entry: Any = None
  for text in (completed.stdout, completed.stderr):
    start = text.find("[")
    if start == -1:
      continue
    try:
      parsed = json.loads(text[start:])
    except Exception:
      continue
    if isinstance(parsed, list) and parsed and isinstance(parsed[0], dict):
      entry = parsed[0]
      break
  if entry is None:
    return {"ok": False, "helpText": f"CodexBar printed no usage record for {AGENT_NAME}."}

  error = entry.get("error")
  if isinstance(error, dict):
    message = str(error.get("message") or f"CodexBar could not read {AGENT_NAME} usage.")
    return {"ok": False, "helpText": message}

  usage = entry.get("usage") if isinstance(entry.get("usage"), dict) else {}
  if AGENT_ID == "openrouter":
    ledger = usage.get("openRouterUsage")
    if isinstance(ledger, dict) and isinstance(ledger.get("balance"), (float, int)):
      balance = {"remaining": ledger["balance"], "currency": "USD"}
      for name, source in (("spent", "totalUsage"), ("funded", "totalCredits")):
        if isinstance(ledger.get(source), (float, int)):
          balance[name] = ledger[source]
      return {"ok": True, "limits": [], "balance": balance, "tierLabel": "Prepaid credits"}
    return {"ok": False, "helpText": "CodexBar returned no OpenRouter credit balance."}
  limits = limits_from_entry(entry)
  if not limits:
    return {"ok": False, "helpText": f"CodexBar returned no rate limits for {AGENT_NAME}."}
  identity = usage.get("identity") if isinstance(usage.get("identity"), dict) else {}
  tier = str(usage.get("loginMethod") or identity.get("loginMethod") or entry.get("plan") or "")
  return {"ok": True, "limits": limits, "tierLabel": tier}


def limit_window_open(entry: dict[str, Any], now: dt.datetime) -> bool:
  raw = str(entry.get("resetsAt") or "")
  if raw == "":
    return True
  try:
    resets_at = dt.datetime.fromisoformat(raw.replace("Z", "+00:00"))
  except Exception:
    return True
  if resets_at.tzinfo is None:
    resets_at = resets_at.replace(tzinfo=dt.timezone.utc)
  return resets_at > now


def collect_limits(force: bool) -> dict[str, Any]:
  result = {"limits": [], "usageStatusText": "", "authHelpText": AUTH_HELP, "tierLabel": ""}
  probe_cache = cache_root() / "grok-limits.json"
  cached = read_fresh_json(probe_cache, float("inf")) or {}
  now = dt.datetime.now(dt.timezone.utc)
  entries = cached.get("limits") if isinstance(cached.get("limits"), list) else []
  fallback = [entry for entry in entries if isinstance(entry, dict) and limit_window_open(entry, now)]
  result["tierLabel"] = str(cached.get("tierLabel") or "")

  fetched_at = number(cached.get("fetchedAtMs")) / 1000
  if fallback and not force and time.time() - fetched_at < PROBE_MIN_INTERVAL_SECONDS:
    result["limits"] = fallback
    return result

  probe = probe_limits()
  if probe["ok"]:
    result["limits"] = probe["limits"]
    result["tierLabel"] = probe["tierLabel"]
    write_json(probe_cache, {
      "fetchedAtMs": round(time.time() * 1000),
      "limits": probe["limits"],
      "tierLabel": probe["tierLabel"],
    })
    return result

  if probe.get("transport"):
    result["retryAdvised"] = True
  if fallback:
    result["limits"] = fallback
  else:
    result["usageStatusText"] = "Grok limits unavailable"
    result["authHelpText"] = probe["helpText"]
  return result


# -------------------------------------------------------------------- record


def main() -> int:
  parser = argparse.ArgumentParser()
  parser.add_argument("--force", action="store_true", help="re-probe limits, ignoring the probe cache")
  parser.add_argument("--limits-only", action="store_true", help="accepted for parity with the other collectors")
  args = parser.parse_args()

  if AGENT_ID == "grok":
    stats = scan_local(grok_home())
    limits = collect_limits(args.force)
  else:
    stats = provider_stats(AGENT_ID, args.limits_only, args.force)
    probe = probe_limits()
    limits = {
      "limits": probe.get("limits", []), "tierLabel": probe.get("tierLabel", ""),
      "usageStatusText": "", "authHelpText": "",
    }
    if not probe["ok"]:
      limits["usageStatusText"] = "Balance unavailable" if AGENT_ID == "openrouter" else "Quota unavailable"
      limits["authHelpText"] = ("Run /usage in agy for current limits." if AGENT_ID == "antigravity"
                                else probe["helpText"])
    if "balance" in probe:
      limits["balance"] = probe["balance"]

  record = {
    "schemaVersion": 1,
    "id": AGENT_ID,
    "name": AGENT_NAME,
    "updatedAt": dt.datetime.now(dt.timezone.utc).isoformat(),
    "ready": bool(stats["totalSessions"] or limits["limits"] or limits.get("balance")),
    "hasLocalStats": True,
    "tierLabel": limits["tierLabel"],
    "usageStatusText": limits["usageStatusText"],
    "authHelpText": limits["authHelpText"],
    "limits": limits["limits"],
  }
  if "balance" in limits:
    record["balance"] = limits["balance"]
  if limits.get("retryAdvised"):
    record["retryAdvised"] = True
  record.update(stats)
  print(json.dumps(record, separators=(",", ":"), sort_keys=True))
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
