# Barrage

An intelligent, high-performance **directory and file enumeration tool** written
in Elixir. Barrage combines Elixir's concurrency with smart technology detection
and security analysis to deliver professional-grade web content discovery.

> ⚖️ **For authorized security testing and educational use only.** Only scan
> systems you own or have explicit written permission to test. See the
> [full legal notice](barrage/README.md#️-legal-notice---important).

## 👥 Who it's for

Barrage is built for **developers** and **cybersecurity professionals** who
understand active web scanning and are authorized to run it — penetration
testers and red teams, security researchers and bug bounty hunters, developers
and DevSecOps auditing their own apps, and blue teams. It is **not** a
point-and-click tool for casual or unauthorized use.

## 📦 Download (no Elixir/Erlang required)

Grab a self-contained build for your platform from the
[**latest release**](https://github.com/gurupetach/barrage/releases/latest) —
each bundles the Erlang runtime, so nothing needs to be installed:

| Platform | Asset | Run |
|----------|-------|-----|
| Windows (x86_64) | `barrage-windows-x86_64.zip` | unzip, then `barrage.bat <url>` |
| Linux (x86_64)   | `barrage-linux-x86_64.tar.gz` | `tar xzf …`, then `./barrage <url>` |
| macOS (arm64)    | `barrage-macos-arm64.tar.gz` | `tar xzf …`, then `./barrage <url>` |

## 🚀 Quick start (from source)

Requires Elixir/OTP (see [`.tool-versions`](.tool-versions)).

```bash
cd barrage
mix deps.get
mix escript.build
./barrage https://example.com -t 20 -v
```

> Only scan sites you own or are authorized to test. `example.com` is a
> reserved documentation domain used here as a placeholder.

## 📖 Documentation

The project lives in [`barrage/`](barrage/). See the
[**full README**](barrage/README.md) for features, usage, all command-line
options, sample output, the built-in wordlists, and build instructions.

## 📄 License

See [LICENSE](barrage/LICENSE) for usage restrictions and legal requirements.
