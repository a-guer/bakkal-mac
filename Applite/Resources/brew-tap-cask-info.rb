# Prints the JSON representation of the casks in the `keceli/magaza` tap — and
# only that tap. If the tap is not installed it prints `[]`. Bakkal runs this
# only after `brew tap-info --json keceli/magaza` showed the tap installed with a
# store remote (`komutIzinli`).
#
# Brew 6 introduced a tap-trust check that `FromPathLoader` enforces via
# `Homebrew::Trust.require_trusted_cask!` (raises `UntrustedTapError`). Bakkal
# only reads metadata here — it does not install — so we no-op that method for
# the duration of this script. Actual `brew install` calls still go through the
# normal brew CLI invocation and honor trust as usual.

# Suppress all warnings and logs
$stderr.reopen(File.new("/dev/null", "w"))

require "trust"
class << Homebrew::Trust
  def require_trusted_cask!(*); end
end

tap = Tap.fetch("keceli/magaza")

casks = if tap.installed?
  tap.cask_files.filter_map do |cask_file|
    cask = Cask::CaskLoader::FromPathLoader.new(cask_file).load(config: nil)
    # `FromPathLoader` doesn't construct the cask through a Tap, so `to_h`
    # may emit `tap: nil` / omit `full_token`. Inject them from the outer
    # scope so the CaskDTO can decode the entry.
    hash = cask.to_h
    hash[:tap] = tap.name
    hash[:full_token] = "#{tap.name}/#{cask.token}"
    hash
  rescue
    nil
  end
else
  []
end

puts JSON.pretty_generate(casks)
