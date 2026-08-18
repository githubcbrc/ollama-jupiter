"""Point Jupyternaut at this job's Ollama port. Run inside the container."""
import json
import os
from pathlib import Path

from jupyter_ai_jupyternaut.extension_app import JupyternautExtension

MODELS = {
    "initial_language_model": os.environ.get("CHAT_MODEL", ""),
    "default_completions_model": os.environ.get("COMPLETION_MODEL", ""),
    "default_embeddings_model": os.environ.get("EMBEDDING_MODEL", ""),
}

known = JupyternautExtension.class_traits(config=True)
missing = [t for t in (*MODELS, "model_parameters") if t not in known]
if missing:
    raise SystemExit(f"jupyter-ai moved its config surface; missing traits: {missing}")

api_base = os.environ["OLLAMA_API_BASE"]
settings, params = {}, {}
for trait, model in MODELS.items():
    if not model:
        continue
    # ollama_chat/ not ollama/ — the latter routes to the legacy generate
    # endpoint, where tool schemas are injected into the prompt and the model
    # replies with the tool call as JSON text.
    model_id = f"ollama_chat/{model}"
    settings[trait] = model_id
    params[model_id] = {"api_base": api_base}
settings["model_parameters"] = params

out = Path(os.environ["JUPYTER_CONFIG_DIR"]) / "jupyter_jupyter_ai_jupyternaut_config.json"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps({"JupyternautExtension": settings}, indent=2))
print(f"[jupyter-ai] {sorted(params)}")
