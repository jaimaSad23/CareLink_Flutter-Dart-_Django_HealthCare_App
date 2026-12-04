"""Temporary Render diagnostic. Uses synthetic text only; never prints API key."""
import os
import sys
import re

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings")


def run():
    import django
    django.setup()
    from django.conf import settings
    from google import genai
    from google.genai import types
    from importlib.metadata import version

    key = str(getattr(settings, "GEMINI_API_KEY", "") or "")
    model = str(getattr(settings, "GEMINI_MODEL", "") or "")
    def safe(value):
        text = str(value)
        if key:
            text = text.replace(key, "[REDACTED]")
            if key.strip():
                text = text.replace(key.strip(), "[REDACTED]")
        text = re.sub(r"AIza[0-9A-Za-z_-]+", "[REDACTED]", text)
        return text.replace("\r", " ").replace("\n", " ")[:1200]

    print(f"GEMINI_DIAG model={safe(model)} key_present={bool(key)} sdk={version('google-genai')}", flush=True)
    if not key or not model:
        print("GEMINI_DIAG missing API key or model", flush=True)
        return
    client = genai.Client(api_key=key, http_options=types.HttpOptions(timeout=20000, retry_options=types.HttpRetryOptions(attempts=1)))
    def test(label, contents, config=None):
        try:
            kwargs = {"model": model, "contents": contents}
            if config is not None:
                kwargs["config"] = config
            response = client.models.generate_content(**kwargs)
            print(f"GEMINI_DIAG {label} success; nonempty_text={bool(response.text)}", flush=True)
            return True
        except Exception as exc:
            print(f"GEMINI_DIAG {label} failed: type={type(exc).__name__} code={safe(getattr(exc, 'code', 'unknown'))} status={safe(getattr(exc, 'status', 'unknown'))} message={safe(getattr(exc, 'message', str(exc)))}", flush=True)
            return False

    if test("plain_text", "Hello"):
        from ai_assistant.gemini_service import SYSTEM_INSTRUCTION
        test("chat_config", "Recent conversation (context only): []\nCurrent patient inquiry: Hello", {"system_instruction": SYSTEM_INSTRUCTION, "response_mime_type": "application/json"})


if __name__ == "__main__":
    try:
        run()
    except Exception as exc:
        # Do not print initialization exceptions that might contain secrets.
        print(f"GEMINI_DIAG initialization failed: {type(exc).__name__}", flush=True)
    # Diagnostic failure must not prevent the web service from starting.
    sys.exit(0)
