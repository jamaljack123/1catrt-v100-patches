# 1CatRT patches for one Tesla V100

Nine patches for [1CatRT](https://github.com/1CatAI/1CatRT) 2.1.0, made for running Qwen 4 35B and long chats on a single 32 GB V100. The main one saves chats on your SSD, so they come back in under a second after a restart instead of being read again.

This is an unofficial add-on. 1CatRT itself is the work of [1CatAI](https://github.com/1CatAI) and its contributors.

## What you get

| Patch | What it does | On by default? |
|---|---|---|
| 1 faster reading | Qwen 4 reads long prompts faster when the chat memory is compressed (`--kv-codec tq4_nc`) | Yes |
| 2 long chats | At 204,800 tokens, a follow-up no longer rereads the whole chat | Yes |
| 3 thinking limits | A thinking limit for each effort level | No, set `ONECAT_EFFORT_BUDGETS` |
| 4 loop guard | Ends thinking that goes in circles, then lets the model answer. Works on requests with a thinking limit | Yes, off with `ONECAT_THINK_LOOP_GUARD=0` |
| 5 SSD chats | Saves chats on the SSD and brings them back, also after a restart | No, set `ONECAT_CHAT_DISK_DIR` |
| 6 million-token chats | Follow-ups stay fast in chats up to 1 million tokens, partly kept in normal RAM | Yes |
| 7 faster restore | Saved chats load faster, and changing the size limit keeps them | With 5 |
| 8 save in time | Saves a chat before other chats push it out of memory, so agents taking turns hardly reread | With 5 |
| 9 Muse Glimmer | Saved chats also come back on Muse Glimmer | With 5 |

The patches build on each other. Apply all of them, in order.

## What was measured

One Tesla V100S 32 GB (PCIe) with its power limit at 175 W. Qwen 4 is [Qwen4-35B-A3B-NVFP4A16](https://huggingface.co/philbert440/Qwen4-35B-A3B-NVFP4A16) with the [DFlash2 drafter](https://huggingface.co/RadixArk/Qwen4-35B-A3B-Dflash2). Times are seconds until the first word. Your numbers will differ.

| Test | Without | With |
|---|---|---|
| Reading a new 62K-token prompt (patch 1, middle of 5 runs) | 19.6 s | 13.5 s |
| Reading a new 120K-token prompt (patch 1, average of 2 runs) | 53.9 s | 46.8 s |
| Next message in a 174K chat at `--max-context 204800` (patch 2) | 58.5 s | 0.1 s |
| 25K chat after a restart (patch 5) | 5.7 s | 0.3 s |
| 105K chat after a restart (patch 5) | 24.2 s | 0.9 s |
| 25 agents taking turns, usual wait (patch 8, compared with patches 1 to 7) | 105.6 s | 49.0 s |
| The same agents, tokens read a second time | 1,553,012 | 11,180 |

- Patches 1 and 2 were compared with 1CatRT 2.0.1. The patch 1 times are from 2.0.1 with and without the patch.
- After the 25-agent test and a restart, all 25 chats (26K to 119K tokens) came back in 0.14 to 0.51 s.
- Loop guard: in a test that made Qwen 4 loop in 14 of 30 tries, all 14 were stopped and still ended in an answer or a tool call. It didn't touch 8 long healthy jobs.
- Muse Glimmer: a 15K chat came back after a restart in 0.2 s instead of 12.5 s.

## Install

You need Linux, a V100, CUDA 12.8, `cmake`, `ninja`, `g++`, `git` and [Rust](https://rustup.rs).

```bash
git clone https://github.com/jamaljack123/1catrt-v100-patches.git
cd 1catrt-v100-patches
./apply.sh ../1catrt-patched
./build.sh ../1catrt-patched
```

`apply.sh` downloads the official 1CatRT 2.1.0 into a new folder and adds the patches. `build.sh` builds it there. An existing 1Cat is not touched. `./build.sh ../1catrt-patched test` also runs the unit tests, which don't need the card.

## Run

These are the settings used every day for Qwen 4. Getting the model and making its pack works as in the [1CatRT guide](https://github.com/1CatAI/1CatRT#readme).

```bash
cd ../1catrt-patched
export LD_LIBRARY_PATH="$PWD/build/cpp:/usr/local/cuda-12.8/lib64"
export ONECAT_CHAT_DISK_DIR="$HOME/saved-chats/qwen4"
export ONECAT_CHAT_DISK_GB=20
export ONECAT_EFFORT_BUDGETS=low=2000,medium=8000,high=16000,xhigh=32000
crates/target/release/onecat serve --model MODEL_FOLDER --pack-dir PACK_FOLDER \
  --host 127.0.0.1 --port 8080 --tp 1 --max-concurrency 1 \
  --max-context 204800 --kv-codec tq4_nc --hicache-gb 5 --prefix-state-vram-ratio 0.25 \
  --gpu-memory-util 0.94 --prefill-chunk 2048 --mtp-steps 7
```

For up to 1 million tokens, use `--max-context 1048576 --hicache-gb 10` and turn pictures off with `ONECAT_VISION=0`. With pictures, 928,000 worked with `--prefix-state-vram-ratio 0.17`. Reading 930K tokens the first time takes about 10 minutes.

| Setting | Meaning |
|---|---|
| `ONECAT_CHAT_DISK_DIR` | Folder for saved chats. Use a new, separate one for each model: 1Cat makes it readable only by you |
| `ONECAT_CHAT_DISK_GB` | Most space it may use. The oldest chats go first |
| `ONECAT_EFFORT_BUDGETS` | Thinking limits in tokens for each effort level |
| `ONECAT_EFFORT_DEFAULT` | Level for a request that names none (otherwise `xhigh`) |
| `ONECAT_EFFORT_CEILING` | The most any request gets |

## Good to know

- **Saved chats are private but not encrypted.** Only your user can open the files, but they hold what was in your chats. Delete the folder to delete them.
- SSD saving works with one card, on a model with recurrent states (Qwen 4 and Muse Glimmer were tested), and only when `--max-context` is larger than the card holds by itself. Otherwise the log says that chats are not saved.
- A chat is saved after 60 quiet seconds, at a normal shutdown, or before others push it out. Saving stops when the drive has less than 15 GB free.
- Another engine version, model or chat memory format empties the folder and starts over.
- Many busy agents write a lot: 28.9 GB in 12.5 minutes in the 25-agent test.
- Not tested: more than one card, a power cut during saving, and cards other than the V100S.
- These patches are for 2.1.0 only. On the 1CatRT main branch of December 28, 2026, most of them no longer apply.
- Five files end up slightly over 1CatRT's own file length limit, so its style check reports them.

## Experimental: taking turns

`experimental/10-taking-turns.patch` lets a short question cut in on a long one. `apply.sh` leaves it out. Add it before building with `git apply` in the 1CatRT folder, and run with `ONECAT_TAKE_TURNS=1` and `--max-concurrency 2`. In a 5-minute test with 20 simulated people, questions usually started after 0.6 s instead of 4.3 s, but the longest wait for a new document grew from 32 s to 64 s, and a long answer could pause for up to 18 s.

## How to help

Testing and review are what these patches need most. You don't have to be a programmer to test.

- **Try it and say how it went**, good or bad, in a [new issue](https://github.com/jamaljack123/1catrt-v100-patches/issues/new). Name your card, the model, the start command, and the times with and without the patches. Leave out anything private from your chats.
- **Pick an [open task](https://github.com/jamaljack123/1catrt-v100-patches/issues).** Leave a comment there first, so two people don't do the same work.
- **Send a pull request.** Say what you ran and what came out, and whether AI helped. Your change is shared under the same license as the rest.

Problems that also happen on the official 1CatRT without these patches belong [there](https://github.com/1CatAI/1CatRT/issues).

## Credits

- [1CatAI and contributors](https://github.com/1CatAI/1CatRT): 1CatRT.
- [MunchieKnows](https://github.com/MunchieKnows/1CatRT): the faster reading kernels in patch 1, from [1CatRT pull request 1955](https://github.com/1CatAI/1CatRT/pull/1955). Ported here to 2.1.0 with one added fix.
- MiniMax's MFlashKV: the idea of keeping chats on an SSD. No code was taken from it.
- Patches 2 to 10 and this guide were written with AI help (Claude Code), directed and tested on a real card by [jamaljack123](https://github.com/jamaljack123). No one has reviewed every line by hand, so look it over before you rely on it.

## License

[MITNC-1.0](LICENSE), the same as 1CatRT. Some portions are Apache-2.0. [NOTICE](NOTICE) says which part comes from where.
