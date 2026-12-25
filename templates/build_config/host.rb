# pico test と pico rake が使うホストの VM。要る gem だけを足し、変えたら pico lock を回す
MRuby::Build.new do |conf|
  conf.toolchain :gcc

  conf.cc.defines << "PICORB_PLATFORM_POSIX"
  conf.cc.defines << "MRB_TICK_UNIT=4"
  conf.cc.defines << "MRB_TIMESLICE_TICK_COUNT=3"
  conf.cc.defines << "PICORB_DEBUG"
  conf.cc.defines << "MRB_INT64"
  conf.cc.defines << "MRB_NO_BOXING"
  conf.cc.defines << "MRB_UTF8_STRING"

  conf.picoruby

  conf.linker.libraries << "ssl"
  conf.linker.libraries << "crypto"

  conf.gembox "mruby-posix"
  conf.gembox "minimum"
  conf.gembox "core"
  conf.gembox "stdlib"
  conf.gem core: "picoruby-bin-picoruby"
  conf.gem core: "picoruby-picotest"
  conf.gem github: "minishibakobo/picoruby-picotest-parallel", checksum_hash: "1c6eef44f87a1f57b16b15043717454751b6a3d1"
  conf.gem github: "minishibakobo/picorake", path: "mrbgems/picorake-bin", checksum_hash: "21e7c7f01de2db9c3f707f487d7ee2797638c404"

  conf.gem gemdir: File.expand_path("..", __dir__)
end
