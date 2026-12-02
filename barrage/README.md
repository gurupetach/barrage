# Barrage

An intelligent, high-performance directory and file enumeration tool written in Elixir. Barrage combines Elixir's legendary concurrency with smart technology detection and comprehensive security analysis to deliver professional-grade web content discovery.

## 👥 Who Barrage is for

Barrage is built for **developers** and **cybersecurity professionals** — people
who understand what active web scanning does and are authorized to run it. It is
**not** a point-and-click tool for casual or unauthorized use.

- **Penetration testers & red teams** — content discovery during authorized engagements.
- **Security researchers & bug bounty hunters** — enumerating endpoints on in-scope targets.
- **Developers & DevOps/DevSecOps** — auditing your *own* apps for exposed configs,
  backups, debug endpoints, and leftover files before they reach production.
- **Blue teams** — understanding what an attacker would surface on your infrastructure.

Using it effectively assumes familiarity with HTTP, status codes, and web application
structure — and, above all, that you have **explicit authorization** to scan the target
(see the legal notice below).

## ⚖️ **LEGAL NOTICE - IMPORTANT**

🚨 **This tool is for AUTHORIZED security testing and educational purposes ONLY.**

**Before using Barrage, you MUST:**
- Own the target system, OR
- Have explicit written permission to test the target system, OR  
- Be conducting authorized security research

**Unauthorized scanning may violate:**
- Computer Fraud and Abuse Act (CFAA) in the US
- Similar cybersecurity laws in your jurisdiction
- Terms of service of target systems
- Privacy and data protection regulations

**By using this tool, you agree to:**
- Comply with all applicable laws and regulations
- Accept full legal responsibility for your actions  
- Use results only for legitimate security purposes
- Implement responsible disclosure for vulnerabilities found

**See [LICENSE](LICENSE) for complete usage restrictions and legal requirements.**

## ✨ Key Features

### 🧠 **Intelligent Scanning**
- **Automatic Technology Detection**: Identifies frameworks (Phoenix, Laravel, WordPress, Django, React, Vue, Node.js)
- **Comprehensive Wordlist Coverage**: Always uses ALL technology-specific wordlists for maximum coverage
- **Built-in Security Probes**: Always checks a built-in `security-audit` path set (secrets, VCS metadata, backups, configs, debug/info endpoints, admin panels) on every scan — vulnerability detection is **not limited to your `-w` wordlist**
- **File Type Recognition**: Automatically categorizes discovered content

### 🔎 **Vulnerability Detection**
- **Exposed Credentials — revealed**: surfaces the *actual leaked secret values* (grouped by URL in an `EXPOSED CREDENTIALS` section) so you know exactly what to rotate. Parses env/YAML, PHP `define()`, JSON, and .NET connection strings, and recognizes AWS/GitHub/Stripe/SendGrid/JWT/PEM key shapes
- **Database Error Disclosure**: identifies the leaking engine (MySQL, PostgreSQL, Oracle, MS SQL Server, SQLite, SQLSTATE) from error signatures in responses
- **Config / backup / VCS exposure**: `.env`, `wp-config.php`, `.git/config`, `backup.sql`, open directory listings, and more
- **Misconfiguration checks**: missing security headers, insecure session cookies, version/banner disclosure
- **Error-status aware**: reports and analyzes `5xx` responses (incl. `500`) — error pages leak the most
- **Low false-positive active scan** (`--deep-scan`): injection findings require strong, baseline-aware evidence

### ⚡ **High Performance**
- **Massive Concurrency**: Leverages Elixir's actor model for thousands of concurrent requests
- **Fault Tolerance**: Failed requests don't crash the scan thanks to OTP supervision
- **Memory Efficient**: Lightweight processes consume minimal resources
- **Configurable Threading**: Tune concurrency based on target capacity

### 🎯 **Smart Output**
- **Technology Tags**: `[Phoenix]` `[WordPress]` `[Laravel]` for discovered frameworks
- **Security Warnings**: `⚠ SQL Error` `⚠ Git Exposed` `⚠ ENV File` for vulnerabilities  
- **File Type Labels**: `[PHP]` `[JS]` `[JSON]` `[CFG]` for content classification
- **Color-coded Results**: Status codes, technologies, and warnings with distinct colors

## Installation & Usage

### 🚀 **Quick Start**

#### **Option 1: Download Binary (Requires Elixir)**

```bash
# Download the escript binary
curl -L -o barrage https://github.com/gurupetach/barrage/releases/latest/download/barrage
chmod +x barrage

# Install Elixir if not already installed
# Ubuntu/Debian:
sudo apt install elixir
# Or use official installer:
# curl -fsSL https://install.elixir-lang.org | bash

# Run the tool
./barrage https://example.com
```

#### **Option 2: Use with Docker (No Local Installation)**

```bash
# Run with Docker (self-contained)
docker run --rm -it elixir:1.14 bash -c "
  curl -L -o barrage https://github.com/gurupetach/barrage/releases/latest/download/barrage &&
  chmod +x barrage &&
  echo 'I AGREE' | ./barrage https://example.com
"
```

### 🛠️ **Building from Source**

#### **Standard Build (Escript)**

```bash
# Clone and build
git clone https://github.com/gurupetach/barrage.git
cd barrage
mix deps.get
MIX_ENV=prod mix escript.build
./barrage https://example.com
```

#### **Experimental: Standalone Binary (In Development)**

⚠️ **Note**: Standalone binary support is experimental and has known HTTP client issues.

```bash
# Prerequisites: Install Zig for cross-platform builds
sudo snap install zig --classic

# Build standalone version (has HTTP issues currently)
git clone https://github.com/gurupetach/barrage.git
cd barrage
./build.sh --standalone-only
```

### 🎯 **Build Script Options**

```bash
# Build escript (recommended and stable)
./build.sh --escript-only

# Build standalone binary (experimental)
./build.sh --standalone-only

# Build both versions
./build.sh
```

> **Note:** the `./barrage` escript requires Erlang/OTP to be installed to run.
> On Windows, invoke it as `escript barrage <target-url>`.

### Prebuilt binaries (no Elixir/Erlang install required)

For users who don't have Elixir or Erlang installed, use a **self-contained
release**, which bundles the Erlang runtime. Prebuilt archives are produced by
the *Build release binaries* GitHub Actions workflow and attached to each
GitHub **Release** (also available as artifacts on the **Actions** tab):

| Platform | Download | Run |
|----------|----------|-----|
| Windows (x86_64) | `barrage-windows-x86_64.zip` | unzip, then `barrage.bat <url>` |
| Linux (x86_64)   | `barrage-linux-x86_64.tar.gz` | `tar xzf`, then `./barrage <url>` |
| macOS (arm64)    | `barrage-macos-arm64.tar.gz` | `tar xzf`, then `./barrage <url>` |

All the usual options work, e.g. `barrage.bat http://example.com -t 20 -v`
(Windows) or `./barrage http://example.com -t 20 -v` (Linux/macOS).

To build a release yourself (on a machine with Elixir/OTP for that platform):
```bash
MIX_ENV=prod mix release
```
The output is under `_build/prod/rel/barrage/`; run the `barrage` launcher
(`barrage.bat` on Windows) from there.

> Windows SmartScreen or macOS Gatekeeper may warn about an unsigned binary from
> an unknown publisher — that's expected for an unsigned open-source build. On
> macOS you may need to allow it in *System Settings → Privacy & Security*.

## Usage

### Basic Usage

```bash
# Intelligent scan with automatic technology detection (default)
./barrage https://example.com

# Manual wordlist with high concurrency
./barrage -w /path/to/wordlist.txt -t 50 https://example.com

# Target specific file types
./barrage -x php,html,js,json https://example.com
```

### 🧠 **Intelligent Scanning Examples**

```bash
# Comprehensive scan with technology detection
./barrage https://wordpress-site.com
# Output: Detected technologies: WordPress
# Uses: common.txt + ALL technology wordlists for comprehensive coverage

# Comprehensive scan with multiple technologies detected
./barrage https://complex-app.com
# Output: Detected technologies: PHP/Laravel, React
# Uses: common.txt + ALL technology wordlists for maximum coverage

# Technology detection helps with output analysis
./barrage https://phoenix-app.com  
# Output: Detected technologies: Elixir/Phoenix
# Uses: common.txt + ALL technology wordlists, highlights Phoenix-specific findings

# Disable intelligent mode for faster basic scan
./barrage --intelligent false https://example.com
```

### 🚀 **Advanced Examples**

```bash
# Comprehensive security scan with verbose output
./barrage -v -t 30 -x php,html,txt,js,css,json,xml https://target.com

# Quiet mode for scripting (no banner, errors only)
./barrage -q -s 200,403 https://example.com

# Custom timeout and User-Agent for evasion
./barrage --timeout 15 -a "Mozilla/5.0 (Windows NT 10.0)" https://example.com

# Recursive directory scanning (experimental)
./barrage -r --max-depth 2 -t 20 https://example.com
```

### Command Line Options

```
USAGE:
    barrage [OPTIONS] URL

ARGS:
    URL        Target URL (e.g., http://example.com)

FLAGS:
    -v, --verbose        Enable verbose output
    -q, --quiet          Suppress banner and errors
    --help               Show help message
    --version            Show version

OPTIONS:
    -w, --wordlist       Path to wordlist file (default: wordlists/common.txt)
    -t, --threads        Number of concurrent threads (default: 10)
    -x, --extensions     File extensions to search for (comma separated)
    -s, --status-codes   Status codes to report (default covers success, redirects,
                         auth and client/server errors incl. 500; add 404 to also
                         report not-found responses)
    --timeout            HTTP timeout in seconds (default: 10)
    -a, --user-agent     Custom User-Agent string (default: Barrage/0.1.0)
    --intelligent        Enable intelligent scanning with technology detection (default: true)
    --deep-scan          Enable active vulnerability scanning (injection probes); default: false
    --fetch-credentials  Fetch and analyze sensitive files for exposed credentials; default: false
    -r, --recursive      Enable recursive directory scanning (default: false)
    --max-depth          Maximum recursion depth for recursive scanning (default: 3)
```

## 📊 **Sample Output**

### Basic Scan
```
=====================================================
Barrage v0.1.0
by Peter Achieng
=====================================================

Detected technologies: WordPress, PHP/Laravel
Target:     https://example.com/
Wordlists:  wordlists/common.txt + all technology wordlists
Threads:    10
Extensions: 
Requests:   324
Status codes: 200, 301, 302, 403

Starting comprehensive scan...

200      1.2KB    https://example.com/wp-admin/       [PHP] [WordPress] ⚠ Missing Headers
301       312B    https://example.com/wp-content/     [WordPress] 
403      4.5KB    https://example.com/.env            [CFG] ⚠ ENV File, Password
200     15.3KB    https://example.com/config.php      [PHP] [Laravel] ⚠ Config File
200      2.1KB    https://example.com/api/graphql     [JSON] [Laravel] 
500       845B    https://example.com/debug.php       [PHP] ⚠ PHP Error, Exception

===============================================================
SCAN COMPLETE
===============================================================
Total requests: 324
Status 200: 4 responses
Status 301: 1 responses  
Status 403: 1 responses
Status 500: 1 responses
Status 404: 317 responses
===============================================================
```

### Security-Focused Output
```bash
./barrage -v https://vulnerable-site.com

# Example findings:
200      1.5KB    /backup.sql                [DB] ⚠ Backup File, SQL Error
403       2KB     /.git/config              [CFG] ⚠ Git Exposed
200      850B     /phpinfo.php              [PHP] ⚠ PHP Error, Debug Info  
200      1.2KB    /.env                     [CFG] ⚠ ENV File, Secret, API Key
```

## 📁 **Technology-Specific Wordlists**

Barrage includes specialized wordlists for different technologies:

### **Built-in Wordlists**
- `elixir-phoenix.txt` - Phoenix LiveView, channels, OTP endpoints
- `wordpress.txt` - WP admin, plugins, themes, REST API  
- `php-laravel.txt` - Artisan, Eloquent, Blade, config files
- `django-python.txt` - Admin panel, migrations, static files
- `react-next.txt` - Next.js routing, API routes, SSG paths
- `vue-nuxt.txt` - Nuxt components, SSR, middleware
- `nodejs-express.txt` - NPM files, Express routes, middleware

### **Custom Wordlists**
Create text files with one word per line:
```
admin
api/v1  
api/v2
.env
backup
config
dashboard
```

## 🚀 **Performance & Security Tips**

### **Performance Optimization**
- **Start conservatively** (10-20 threads) and scale based on target response
- **Comprehensive coverage** - All technology wordlists are used for maximum discovery
- **Monitor target health** to avoid overwhelming servers with 400+ requests
- **Combine strategic extensions** based on technology detection results

### **Security Best Practices**  
- **Respect robots.txt** and rate limits during authorized testing
- **Use custom User-Agents** to avoid basic detection
- **Enable verbose mode** to capture maximum security findings
- **Analyze security warnings** for configuration issues and exposures

## 🏗️ **Why Elixir for Security Tools?**

Barrage leverages Elixir's unique advantages for professional security tooling:

### **Concurrency & Performance**
- **Actor Model**: Handle 100k+ concurrent HTTP requests efficiently  
- **Lightweight Processes**: Each request runs in isolated 2KB process
- **No Thread Limits**: Scale beyond traditional threading constraints

### **Reliability & Fault Tolerance**
- **OTP Supervision**: Individual request failures don't crash scans
- **Built-in Recovery**: Automatic restart of failed processes
- **Memory Safety**: No buffer overflows or memory leaks

### **Production Ready**
- **Battle Tested**: Powers high-traffic systems like Discord, Pinterest  
- **Hot Code Swapping**: Update scanning logic without stopping
- **Distributed Computing**: Scale across multiple machines seamlessly

## 🧪 **Testing & Quality**

Barrage includes comprehensive test coverage for reliability:

```bash
# Run all tests
mix test

# Run with coverage report  
mix test --cover

# Test specific modules
mix test test/barrage/technology_detector_test.exs
```

### **Test Coverage**
- **71 comprehensive tests** covering all major functionality
- **Technology detection tests** for framework identification
- **Security analysis tests** for vulnerability detection  
- **Output formatting tests** for intelligent display
- **HTTP client tests** for reliable networking
- **Wordlist processing tests** for file handling

## 📦 **Binary Distribution & Architecture**

### **Two Distribution Options**

Barrage offers two build variants to suit different deployment scenarios:

#### **1. Escript Binary (Current Release)**
- **Size**: ~2.4MB  
- **Dependencies**: Requires Erlang/Elixir runtime installed
- **Compatibility**: Systems with Elixir >= 1.14
- **Status**: ✅ **Stable and fully functional**
- **Advantages**:
  - Reliable HTTP client handling
  - Fast startup time
  - Easy to modify and rebuild
  - Battle-tested in production

#### **2. Standalone Binary (Experimental)**
- **Size**: ~16MB
- **Dependencies**: None - completely self-contained
- **Runtime**: Embedded Erlang/Elixir runtime via Burrito
- **Status**: ⚠️ **In development - has HTTP client issues**
- **Compatibility**: Any Linux x86_64 system (when working)
- **Current Issues**:
  - HTTP client race conditions with concurrent requests
  - ETS table initialization problems
  - Not recommended for production use yet

### **Cross-Platform Support**

**Current Status:**
- ✅ **Linux** (x86_64) - Escript version fully supported and stable
- 🚧 **Windows/macOS** - Experimental Burrito support (in development)

**For immediate cross-platform use:**
- Use Docker containers with the escript version
- Install Elixir on target systems
- Wait for standalone binary fixes to be completed

### **Technical Implementation**

**Current (Stable):**
- **Escript**: Elixir script with embedded bytecode and wordlists
- **HTTP Client**: HTTPoison with hackney backend
- **Concurrency**: Elixir Task-based concurrent scanning

**Experimental (In Development):**
- **Burrito**: Self-contained executables with embedded ERTS
- **Static Linking**: No external library dependencies  
- **Zig Build System**: Cross-platform compilation capabilities
- **Issue**: HTTP client initialization in standalone environment

## Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

