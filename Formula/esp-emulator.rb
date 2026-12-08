# frozen_string_literal: true

require_relative "../lib/esp_emulator_tap/release"

# Tracks GitHub Releases at install time. Version, URL and sha256 are not
# pinned: EspEmulatorTap::Release picks the highest vX.Y.Z tag (never
# relay-v* or RCs) and the asset digest GitHub stores on that tarball.
class EspEmulator < Formula
  desc "Emulator for ESP32 series SoCs"
  homepage "https://github.com/espressif/esp-emulator"
  license "Apache-2.0"

  live = begin
    require "utils/curl"
    EspEmulatorTap::Release.resolve(
      platform: EspEmulatorTap::Release.platform(macos: OS.mac?, arm: Hardware::CPU.arm?),
      http:     lambda { |url|
        out = Utils::Curl.curl_output("--fail", "--location", url)
        unless out.status.success?
          raise EspEmulatorTap::Release::Error, "GET #{url} failed: #{out.stderr}"
        end

        out.stdout
      },
    )
  rescue EspEmulatorTap::Release::Error => e
    odie e.message
  end

  version live.fetch(:version)
  url live.fetch(:url)
  sha256 live.fetch(:sha256)

  on_macos do
    depends_on arch: :arm64
  end

  def install
    bin.install "esp-emu"
  end

  def caveats
    <<~EOS
      The command is `esp-emu`. This formula follows GitHub Releases, so
      `brew upgrade esp-emulator` picks up a new tag. Do not run
      `esp-emu update` on a Homebrew install.
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/esp-emu --version")
  end
end
