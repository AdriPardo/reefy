require "base64"

# Turns the App Store Connect .p8 secret into a PEM.
# Accepts the PEM itself (real newlines or literal \n) or the base64 of that file.
module AscKey
  module_function

  def pem(raw)
    text = raw.to_s.strip
    if (text.start_with?('"') && text.end_with?('"')) ||
        (text.start_with?("'") && text.end_with?("'"))
      text = text[1..-2].strip
    end
    text = text.gsub("\\n", "\n") if text.include?("\\n")
    return text.strip if text.include?("PRIVATE KEY")

    decoded = Base64.decode64(text).dup.force_encoding("UTF-8")
    unless decoded.valid_encoding?
      raise(
        "APP_STORE_CONNECT_API_KEY must be the AuthKey .p8 PEM, or the base64 of that file. " \
          "See docs/ios-release.md."
      )
    end
    decoded = decoded.delete_prefix("\uFEFF").strip
    return decoded if decoded.include?("PRIVATE KEY")

    raise(
      "APP_STORE_CONNECT_API_KEY must be the AuthKey .p8 PEM, or the base64 of that file. " \
        "See docs/ios-release.md."
    )
  end
end

if $PROGRAM_NAME == __FILE__
  sample = "-----BEGIN PRIVATE KEY-----\nABC\n-----END PRIVATE KEY-----\n"
  expected = sample.strip
  raise "raw PEM" unless AscKey.pem(sample) == expected
  raise "escaped PEM" unless AscKey.pem(sample.gsub("\n", "\\n")) == expected
  raise "quoted PEM" unless AscKey.pem("\"#{sample}\"") == expected
  encoded = Base64.strict_encode64(sample)
  raise "base64 PEM" unless AscKey.pem(encoded) == expected
  raise "wrapped base64" unless AscKey.pem(encoded.scan(/.{1,16}/).join("\n")) == expected
  begin
    AscKey.pem("not-a-key")
    raise "expected rejection"
  rescue RuntimeError
  end
  puts "asc_key ok"
end
