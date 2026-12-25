module Pico
  module VM
    # 使う VM が pico.lock の PicoRuby なら、その path を返す
    def self.verify(path, lock, shell)
      shown = shell.try(path, "--version").to_s
      found = shown.match(/\Apicoruby (\S+) \(\S+ ([0-9a-f]{7,40})\)/)
      raise Error, "#{path} は PicoRuby として動きません" if found.nil?
      return path if found[1] == lock.version && lock.revision.start_with?(found[2])

      raise Error, "PicoRuby が pico.lock と違います\n" \
                   "  動いているもの: #{found[1]} (#{found[2]}) #{path}\n" \
                   "  pico.lock: #{lock.version} (#{lock.revision[0, 8]})\n" \
                   "rbenv install picoruby-#{lock.version} で入れるか、PICORUBY に picoruby の場所を入れてください"
    end
  end
end
