# JupyterLab + AI assistant on Ibex

A GPU JupyterLab session with a coding assistant that runs entirely on the
cluster.

## Setup (once)

Clone this repo on your own machine, then copy just the scripts to Ibex:

```bash
git clone https://github.com/githubcbrc/ollama-jupyter.git
cd ollama-jupyter
ssh <user>@glogin.ibex.kaust.edu.sa 'mkdir -p ~/ollama-jupyter'
scp -p scripts/* <user>@glogin.ibex.kaust.edu.sa:~/ollama-jupyter/
```

Re-run that `scp` any time you pull an update.

## Starting a session

```bash
ssh <user>@glogin.ibex.kaust.edu.sa
cd ~/ollama-jupyter && ./submit.sh
```

The first run downloads ~15 GB of container and ~16 GB of models before it
submits anything — give it 10–15 minutes. Later runs skip straight to the queue.

When the job starts you get:

```
================================================================================
 On your laptop, in a new terminal (Leave it open, Ctrl-C to close):

   ssh -N -L 12345:gpu123-1.ibex.kaust.edu.sa:12345 you@glogin.ibex.kaust.edu.sa

 Then open:

   http://localhost:12345/lab?token=123abc...
================================================================================
```

Run that `ssh -N` line on your laptop. Leave it open and open the URL in your browser.

## Using the assistant

- **Jupyternaut** — the chat icon in the left sidebar. Already configured.
  **Leave the model picker on "Default"**: the dropdown lists thousands of cloud
  models you have no access to, and picking one gives an API error.
- **In a notebook cell:**

  ```
  %%ai coder
  Write the fibanaci function in python and explain it.
  ```

  The prompt goes on the lines *after* `%%ai coder` — a cell containing only the
  magic line is an empty prompt.

The first reply of a session takes 30–60 s while the model loads into GPU
memory. After that it should be faster.

## Tear Down

```bash
scancel <jobid>
```

The job id is printed at submission. Sessions also end on their own at the
walltime limit (4 h by default) — **JupyterLab dies with the job**, so keep work
in `/ibex/user/$USER/ollama-jupyter/work`, which persists.

## Settings

Defaults are in `config.sh` (next to `submit.sh` on Ibex); override by exporting:

`JOB_TIME`, `JOB_GPU`, `JOB_CPUS`, `JOB_MEM`, `CHAT_MODEL`, `COMPLETION_MODEL`,
`EMBEDDING_MODEL`, `ROOT`.

Changing `CHAT_MODEL` is trickier than it looks — the assistant needs a model
that emits real tool calls and does not stream reasoning tokens. Make sure you 
swap with models that do not break the chat functionality.

