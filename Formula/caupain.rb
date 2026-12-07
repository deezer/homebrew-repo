class Caupain < Formula
  desc "Your best buddy for keeping versions catalogs up to date!"
  homepage "https://github.com/deezer/caupain"
  url "https://github.com/deezer/caupain/archive/refs/tags/v1.11.2.tar.gz"
  sha256 "34d71810eb0cc9f0f95c6d6766a371d8f11aa3103ce373c69e8a5792db9b69c0"
  license "MIT"
  head "https://github.com/deezer/caupain.git", branch: "main"

  bottle do
    root_url "https://github.com/deezer/homebrew-repo/releases/download/caupain-1.11.2"
    sha256 cellar: :any_skip_relocation, arm64_tahoe:   "0fdf67c3db25aee4efe1642a130056a0c40927cfd09e57ecd673797f1115f856"
    sha256 cellar: :any_skip_relocation, arm64_sequoia: "71843c597a040cf1c757c44e7e95a66113cababb76d49be31bf8f55ccb2909a6"
    sha256 cellar: :any,                 x86_64_linux:  "4b710603887a1ec36d8e1b7b3784e0155e5ca8d986231e74105061bc3a67fb24"
  end

  depends_on "openjdk" => :build

  # generateCompletions.sh is a zsh script.
  uses_from_macos "zsh" => :build
  # Okio links the native binary against libz.
  uses_from_macos "zlib"

  on_macos do
    # Upstream only builds a macosArm64 native binary.
    depends_on arch: :arm64
  end

  on_linux do
    # Kotlin/Native cannot run on Linux arm64 hosts, so only x86_64 is buildable.
    depends_on arch: :x86_64
  end

  def install
    # gradlew splits GRADLE_OPTS with xargs: keep it on one line and without nested quotes,
    # otherwise the whole variable is dropped. Options containing spaces go on the command line.
    ENV["GRADLE_OPTS"] = "-Dorg.gradle.configureondemand=true " \
                         "-Dkotlin.incremental=false " \
                         "-Dorg.gradle.project.kotlin.incremental.multiplatform=false " \
                         "-Dorg.gradle.project.kotlin.native.disableCompilerDaemon=true " \
                         "-Dorg.gradle.configuration-cache=false"
    folder = OS.mac? ? "macosArm64" : "linuxX64"
    gradle_args = [":cli:#{folder}Binaries", "-Dorg.gradle.jvmargs=-Xmx12g -Dfile.encoding=UTF-8"]
    # Kotlin/Native calls its own linker, bypassing Homebrew's shims, so the binary gets no RPATH
    # and would load the system libz. Point it at Homebrew's zlib, which is keg-only on Linux.
    gradle_args << "-Pcaupain.linux.rpath=#{formula_opt_lib("zlib")}" if OS.linux?
    system "./gradlew", *gradle_args
    bin.install "cli/build/bin/#{folder}/releaseExecutable/caupain.kexe" => "caupain"
    # Regenerate the completion scripts so they always match this version's options.
    system "zsh", "./generateCompletions.sh"
    bash_completion.install "cli/completions/bash-completion.sh" => "caupain"
    fish_completion.install "cli/completions/fish-completion.sh" => "caupain.fish"
    zsh_completion.install "cli/completions/zsh-completion.sh" => "_caupain"
  end

  # TODO: remove in a later release, once most users have upgraded past 1.11.2.
  def caveats
    <<~EOS
      If you upgraded from a version before 1.11.2, zsh completion for caupain only
      starts working once zsh's completion cache is rebuilt. Run this once in zsh,
      then open a new shell:
        rm -f "$_comp_dumpfile"*
    EOS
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
