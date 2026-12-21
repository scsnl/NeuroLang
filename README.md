# NeuroLang local installer

A one-step script that installs **[NeuroLang](https://github.com/NeuroLang/NeuroLang)** on your own computer and runs its web page in the background. You can then ask neuroimaging questions in plain English, answered by **your own Claude (or ChatGPT) subscription**, without needing API keys or a shared server.

> This is an unofficial helper maintained by our lab. NeuroLang itself is developed by the Mind team at Inria (Demian Wassermann and colleagues). For everything about the tool, see the official project: **https://github.com/NeuroLang/NeuroLang** · documentation: **https://neurolang.github.io**

---

## What is NeuroLang?

NeuroLang is a probabilistic logic programming language for neuroimaging. Questions that span several sources, such as coordinate-based meta-analysis databases, brain atlases, tractography and ontologies, are written as one logic program, and a single engine evaluates it over all the sources while keeping track of uncertainty.

In the web page you can:

- **Ask in English.** An AI agent writes the NeuroLang (Datalog) query for you, checks it, runs it, and translates it back into English so you can verify that it answered your question.
- **Write queries yourself** in the Query box, for example `ans(s) :- mentions(s, "pain")`.
- **See the results** as a table, on the brain (axial, coronal and sagittal views plus 3D), or as a graph, and **download them as NIfTI** files.

This installer sets up the `neurosynth_disconnectome7t` engine: the Neurosynth meta-analysis database combined with a dense 7 T tractogram from the Human Connectome Project (Disconnectome7T) and standard atlases (Schaefer, Tian, FreeSurfer, Harvard-Oxford). This lets you ask questions that link task activations to white-matter connections, for example:

- *Which studies mention pain?*
- *What fraction of the white-matter streamlines of the left posterior cingulate (precuneus) parcel go to each other region?*

You can try NeuroLang without installing anything on the public server, **https://neurolang.inria.fr** (*Continue as a guest*). Note that guests must bring an API key to use the English assistant; this installer is how you use your own subscription instead.

---

## Quick start (macOS)

Setup takes about 10–30 minutes, mostly waiting for downloads.

1. **Download this repository.** Click the green **Code** button, then **Download ZIP**, and unzip it. Or clone it:
   ```bash
   git clone <this-repository-URL> ~/neurolang-installer
   ```
2. **Open Terminal.** Press `⌘ + Space`, type **Terminal**, and press Return.
3. **Run the script.** In this example the ZIP was unzipped in Downloads; adjust the path if your copy is elsewhere:
   ```bash
   bash ~/Downloads/neurolang-installer-main/install-neurolang.sh
   ```
   If macOS offers to install the "command line developer tools" (needed for `git`), click **Install**, then run the command again.
4. **Choose an assistant** when asked: `1` for Claude (recommended), `2` for ChatGPT (experimental), or `3` for API key.
5. **Sign in** when your browser opens. Use your **Stanford account**, and choose to sign in with your **Claude subscription**, not the Anthropic Console.
6. **Wait.** A row of dots means the first download and preparation of the data is running, which takes a few to twenty minutes. Keep Terminal open. When it is ready, the page opens and Terminal shows `Done 🎉`.
7. **Bookmark** `http://127.0.0.1:8766`.

That's it. The page now starts automatically every time you log in to your Mac. Just click the bookmark.

**Linux** works the same way. **Windows:** install [WSL](https://learn.microsoft.com/windows/wsl/install) (Ubuntu) and run the script inside the Ubuntu terminal.

---

## Choosing an AI assistant

| Option | Uses | Cost | Notes |
|---|---|---|---|
| **1 · Claude** (recommended) | Your Claude subscription, through [Claude Code](https://code.claude.com) | Counts toward your plan's usage limits | Officially supported by NeuroLang. Stanford users can request [Claude for Education](https://uit.stanford.edu/service/claude), which includes Claude Code. |
| **2 · ChatGPT** (experimental) | Your ChatGPT subscription, through the [Codex CLI](https://github.com/openai/codex) | Counts toward your plan's usage limits | NeuroLang has no built-in ChatGPT support. The script adds a small bridge, so answers are slower and quality may vary. |
| **3 · API key** | A key you type into the web page | Billed per use | Works with the [Stanford AI API Gateway](https://uit.stanford.edu/service/ai-api-gateway), OpenAI or Anthropic. |

To switch later, run the script again with `--assistant claude`, `--assistant chatgpt` or `--assistant apikey`.

**API key mode setup:** in the web page, click **API key**, fill in one of the following, and tick *remember* (the key is stored only in your browser):

- **Stanford AI API Gateway:** Provider *Other, OpenAI-compatible*, address `https://aiapi-prod.stanford.edu/v1`, your Gateway key, and a model name. To list the available models:
  ```bash
  curl https://aiapi-prod.stanford.edu/v1/models -H "Authorization: Bearer YOUR_KEY"
  ```
- **OpenAI:** Provider *OpenAI* with your OpenAI API key. Change the model to the one you want.
- **Anthropic:** Provider *Anthropic* with your Anthropic API key.

---

## Everyday use

- Open `http://127.0.0.1:8766`. Right after you log in, give it a minute or two to start.
- Type a question in **Ask in English** and press **Ask** (or `⌘ + Enter`).
- Open **Assistant steps** to see the query the agent wrote and its back-translation into English. Always check that the back-translation matches what you meant.
- Use **Refine** to adjust the last answer ("only the top 10 regions", "use the right hemisphere instead").
- Use the **Table / Brain / Graph** tabs to view results, and **Download NIfTI** to take maps into FSLeyes, MRIcroGL, nilearn, etc.

**Re-running the script is the fix for most things.** It updates NeuroLang and Claude Code (or Codex), tests that your sign-in actually works by asking one tiny question, signs you in again if needed, and restarts the background service. It reuses your previous choices.

---

## Options

```bash
bash install-neurolang.sh [options]
```

| Option | Meaning |
|---|---|
| `--assistant claude\|chatgpt\|apikey` | Choose the assistant without the menu |
| `--dir DIR` | Where to put the NeuroLang code (default `~/NeuroLang`) |
| `--data-dir DIR` | Where to put the data (default `~/neurolang_data`; needs a few GB) |
| `--engine NAME\|all` | Engine to offer (default `neurosynth_disconnectome7t`; `all` takes longer to prepare) |
| `--port N` | Port of the web page (default `8766`) |
| `--embeddings` | Also install semantic search over abstracts (large: PyTorch) |
| `--claude-model NAME` | `sonnet` (default), `opus` or `haiku` |
| `--codex-model NAME` | Model for ChatGPT mode |
| `--no-service` / `--service` | Don't run in the background (creates `start-neurolang.sh` instead) / turn the background service back on |
| `--uninstall-service` | Stop and remove the background service (code and data are kept) |
| `-y`, `--yes` | Unattended: accept all defaults |

---

## Troubleshooting

**`zsh: command not found: claude` (or `uv`, `codex`)**
These tools live in `~/.local/bin`. The script adds that folder to your `~/.zshrc` (or `~/.zprofile`), but only new terminals pick it up. Open a new Terminal window. To fix the current one:
```bash
export PATH="$HOME/.local/bin:$PATH"
```

**`zsh: permission denied: ~/.zshrc`**
The file belongs to another user, often because it was once edited with `sudo`, for example when installing conda. Take it back (this asks for your Mac password), then run the script again:
```bash
sudo chown "$(whoami)" ~/.zshrc ~/.zprofile
```

**The page says *Failed to authenticate: OAuth session expired* (or a similar sign-in error)**
Your Claude sign-in expired. Run the script again: it detects this and opens the sign-in page. To do it by hand instead:
```bash
claude auth logout
claude auth login --claudeai
claude -p "Say hi"      # should reply
```
Make sure you sign in with your Stanford **Claude for Education** account.

**The page says *The server could not download the engine's data***
Click **Try again**: most failures are temporary network problems. If it keeps failing, try another network (for example a phone hotspot, or with or without VPN), because the data comes from GitHub, `gitlab.inria.fr` and `neurovault.org`.

**The page doesn't open at all**
Wait a minute after logging in, then check the log:
```bash
tail -30 ~/Library/Logs/neurolang-repl.log                 # macOS
journalctl --user -u neurolang-repl -n 30                  # Linux
```

**Something else**
Run the script again. If that does not help, send the last lines of Terminal (or of the log above) to the repository maintainer.

---

## What gets installed, and where

| What | Where |
|---|---|
| [uv](https://docs.astral.sh/uv/) (Python manager; provides Python 3.12+) | `~/.local/bin/uv` |
| Claude Code or Codex CLI (if chosen) | `~/.local/bin/` |
| NeuroLang source code and its Python environment (about 1 GB) | `~/NeuroLang` |
| Engine data (a few GB) | `~/neurolang_data` |
| Assistant settings | `~/.config/neurolang/llm.yaml` |
| Your installer choices | `~/.config/neurolang/installer.env` |
| Background service | macOS: `~/Library/LaunchAgents/org.neurolang.repl.plist`; Linux: `~/.config/systemd/user/neurolang-repl.service` |

No administrator rights are needed. The background service uses a few GB of memory while it runs. Use `--uninstall-service` to stop it, and run the script again to bring it back.

**To remove everything:** run the script with `--uninstall-service`, then delete `~/NeuroLang`, `~/neurolang_data` and `~/.config/neurolang`.

---

## Subscriptions, privacy and fair use

- **Personal use only.** The page listens only on your own computer (`127.0.0.1`). Do not expose it to the network (for example with `--host 0.0.0.0`). Other people would then be using your subscription, which is not allowed under Anthropic's or OpenAI's terms for individual plans.
- **Your own account, your own allowance.** Questions count toward your own plan's usage limits.
- **What is sent to the AI provider:** your question, descriptions of the engine's tables, and short previews of query results. The underlying databases are public (Neurosynth, HCP-derived tractography, standard atlases). Do not upload restricted or identifiable data through **Upload data** unless your data agreements allow it.
- **Shared lab server?** A single shared web page for everyone is possible with NeuroLang's multi-user server, but it must use API keys (for example a Stanford AI API Gateway key on a lab PTA), not anyone's personal subscription. See [Serving the REPL](https://neurolang.github.io/repl_server.html) in the NeuroLang documentation.

---

## Credits and citation

NeuroLang is developed by the Mind team at Inria and collaborators: https://github.com/NeuroLang/NeuroLang (BSD-3-Clause). If you use NeuroLang in your work, please cite:

> G. E. Zanitti, Y. Soto, V. Iovene, M. V. Martinez, R. O. Rodriguez, G. I. Simari, D. Wassermann. *Scalable Query Answering Under Uncertainty to Neuroscientific Ontological Knowledge: The NeuroLang Approach.* Neuroinformatics, 21(2), 407–425, 2023.

Please also acknowledge the data the engine uses. The full list with references is under **Credits** at the top of the NeuroLang web page; it includes Neurosynth, Disconnectome7T (Thiebaut de Schotten et al., *Nature Communications* 2020) with data from the Human Connectome Project, the Schaefer and Tian atlases, FreeSurfer, and tract_querier.

This installer is an independent convenience script. It is not an official part of NeuroLang, and it is not affiliated with or endorsed by Inria, Anthropic or OpenAI. Problems with the installer itself should go to this repository's maintainer, not to the NeuroLang developers.
