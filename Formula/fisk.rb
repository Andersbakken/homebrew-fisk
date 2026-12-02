class Fisk < Formula
  desc "Distributed compiler client (fiskc) and its local daemon"
  homepage "https://github.com/Andersbakken/fisk"
  url "https://github.com/Andersbakken/fisk.git",
      tag:      "v5.0.26",
      revision: "b814aafe989610f9bd2d5f53f1002ef2416dbc56"
  license "GPL-3.0-or-later"
  head "https://github.com/Andersbakken/fisk.git", branch: "master"

  depends_on "cmake" => :build
  # fiskc links libcrypto statically, so OpenSSL is only needed to build it.
  depends_on "openssl@3" => :build
  depends_on "node"

  uses_from_macos "zlib"

  # The daemon and the monitor are JavaScript bundles. The npm package of the
  # same version ships them prebuilt, so a release install needs no npm
  # toolchain. HEAD builds them from the checkout instead.
  resource "js" do
    url "https://registry.npmjs.org/@andersbakken/fisk/-/fisk-5.0.26.tgz"
    sha256 "cb4f7ee852ad0d4fb141fb98a57d1fd04203aec9636db6c22795ee0172dfdcb2"
  end

  def install
    args = %W[
      -DFISK_SKIP_TYPESCRIPT=ON
      -DFISK_SYSCONFDIR=#{etc}
      -DOPENSSL_ROOT_DIR=#{formula_opt_prefix("openssl@3")}
    ]
    system "cmake", "-S", ".", "-B", "build", *args, *std_cmake_args
    system "cmake", "--build", "build", "--target", "fiskc"
    bin.install "build/bin/fiskc"

    # Putting this directory first in PATH sends every cc/c++/clang/clang++/
    # gcc/g++ through fiskc, which finds the real compiler further down PATH.
    %w[cc c++ clang clang++ gcc g++].each do |name|
      (libexec/"bin").install_symlink bin/"fiskc" => name
    end

    if build.head?
      system "npm", "ci"
      system "npx", "rollup", "-c"
      libexec.install "package.json", "daemon", "monitor"
    else
      resource("js").stage { libexec.install "package.json", "daemon", "monitor" }
    end

    # launchd does not put Homebrew in PATH, so name node explicitly rather
    # than relying on the bundles' #!/usr/bin/env node.
    node = formula_opt_bin("node")/"node"
    { "fisk-daemon" => "daemon/fisk-daemon.js", "fisk-monitor" => "monitor/fisk-monitor.js" }.each do |name, script|
      (bin/name).write <<~SH
        #!/bin/sh
        exec "#{node}" "#{opt_libexec}/#{script}" --config-dir="#{etc}" "$@"
      SH
    end

    # Brew keeps an edited copy across upgrades and puts the new default
    # next to it as *.default.
    (buildpath/"client.conf").write <<~JSON
      {
          "scheduler": "ws://nrdp.corp.netflix.com:8097",
          "socket": "/tmp/fisk.socket"
      }
    JSON
    (buildpath/"daemon.conf").write <<~JSON
      {
          "scheduler": "ws://nrdp.corp.netflix.com:8097",
          "socket": "/tmp/fisk.socket"
      }
    JSON
    (buildpath/"monitor.conf").write <<~JSON
      {
          "scheduler": "ws://nrdp.corp.netflix.com:8097"
      }
    JSON
    (etc/"fisk").install "client.conf", "daemon.conf", "monitor.conf"
  end

  def caveats
    <<~EOS
      Start fisk-daemon now and at login:
        brew services start fisk

      The scheduler and the socket shared by fiskc and fisk-daemon are set in
        #{etc}/fisk/client.conf
        #{etc}/fisk/daemon.conf
      (~/.config/fisk/*.conf overrides them).

      Build systems that point CC/CXX at fiskc themselves (nrdp's configure
      does) only need fiskc in PATH. To send every cc/c++/clang/clang++
      through fisk instead, put this first in PATH:
        #{opt_libexec}/bin
    EOS
  end

  service do
    run [opt_bin/"fisk-daemon"]
    keep_alive true
    log_path var/"log/fisk-daemon.log"
    error_log_path var/"log/fisk-daemon.log"
  end

  test do
    assert_match(/^\d+\.\d+\.\d+/, shell_output("#{bin}/fiskc --fisk-version"))

    socket = testpath/"fisk.socket"
    pid = spawn bin/"fisk-daemon", "--socket=#{socket}", "--cache-dir=#{testpath}/cache",
                "--scheduler=ws://127.0.0.1:9"
    begin
      20.times do
        break if socket.exist?

        sleep 0.5
      end
      assert_path_exists socket
    ensure
      Process.kill("TERM", pid)
      Process.wait(pid)
    end
  end
end
