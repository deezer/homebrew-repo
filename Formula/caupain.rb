class Caupain < Formula
  desc "Your best buddy for keeping versions catalogs up to date!"
  homepage "https://github.com/deezer/caupain"
  url "https://github.com/deezer/caupain/archive/refs/tags/v1.11.1.tar.gz"
  sha256 "ef94be32a56c98f08d6c7f5c765dad8990864ebf1107a52fb80884eb2383f9bb"
  license "MIT"

  bottle do
    root_url "https://github.com/deezer/homebrew-repo/releases/download/caupain-1.11.1"
    rebuild 1
    sha256 cellar: :any_skip_relocation, arm64_tahoe:   "809cad9ad40d3acce56b51b0b473c1eb7d41a75935d72a006433b27fc62a9b09"
    sha256 cellar: :any_skip_relocation, arm64_sequoia: "0e1a0b4ae18f6dfd6f5ca8dc1972754dd30d1381994cd795488b05df79efea53"
    sha256 cellar: :any,                 x86_64_linux:  "b52c60fe3dd7a3ff22b6c1f73d3d11673ddc13e9341b1544eb1b228a517018c1"
  end

  depends_on "openjdk" => :build

  # Okio links the native binary against libz.
  uses_from_macos "zlib"

  on_macos do
    # Upstream only builds a macosArm64 native binary.
    depends_on arch: :arm64
  end

  on_linux do
    depends_on "patchelf" => :build
    # Kotlin/Native cannot run on Linux arm64 hosts, so only x86_64 is buildable.
    depends_on arch: :x86_64
  end

  def install
    # gradlew splits GRADLE_OPTS with xargs: keep it on one line and without nested quotes,
    # otherwise the whole variable is dropped. Options containing spaces go on the command line.
    ENV["GRADLE_OPTS"] = "-Dorg.gradle.configureondemand=true " \
                         "-Dkotlin.incremental=false " \
                         "-Dorg.gradle.project.kotlin.incremental.multiplatform=false " \
                         "-Dorg.gradle.project.kotlin.native.disableCompilerDaemon=true"
    folder = OS.mac? ? "macosArm64" : "linuxX64"
    if OS.linux?
      # Kotlin/Native calls its own linker, bypassing Homebrew's shims, so the
      # binary gets no RPATH and would load the system libz. Point it at Homebrew's
      # zlib, which is keg-only on Linux so it isn't linked into HOMEBREW_PREFIX/lib.
      inreplace "cli/build.gradle.kts",
                'linkerOpts.add("--allow-multiple-definition")',
                "linkerOpts.add(\"--allow-multiple-definition\")\n    " \
                "linkerOpts.addAll(listOf(\"-rpath\", \"#{formula_opt_lib("zlib")}\"))"
    end
    system "./gradlew", ":cli:#{folder}Binaries", "--no-configuration-cache",
           "-Dorg.gradle.jvmargs=-Xmx12g -Dfile.encoding=UTF-8"
    bin.install "cli/build/bin/#{folder}/releaseExecutable/caupain.kexe" => "caupain"
    # Kotlin/Native always links libcrypt.so.1, but caupain uses none of its symbols.
    # Homebrew rejects that system library and its libxcrypt only provides libcrypt.so.2.
    system "patchelf", "--remove-needed", "libcrypt.so.1", bin/"caupain" if OS.linux?
    bash_completion.install "cli/completions/bash-completion.sh" => "caupain"
    fish_completion.install "cli/completions/fish-completion.sh" => "caupain.fish"
    zsh_completion.install "cli/completions/zsh-completion.sh" => "_caupain"
  end

  test do
    resource "testcatalog" do
      url "https://raw.githubusercontent.com/deezer/caupain/refs/heads/main/cli/tests/libs.versions.toml"
      sha256 "0438c2ab962721021790e4fea4ead214b91c5019119593a801c9da562ae374ac"
    end
    resource("testcatalog").stage do
      shell_output("#{bin}/caupain --verbose -i libs.versions.toml")
    end
  end
end
