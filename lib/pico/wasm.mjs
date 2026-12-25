// picoruby-wasm を Node.js で動かす: node wasm.mjs SCRIPT [ARGS]
// wasm から host の file は見えないので、SCRIPT と RUBYLIB の directory を同じ path で wasm の中へ写す
import { existsSync, readFileSync, readdirSync, statSync, writeSync } from "node:fs"
import { dirname, join, resolve } from "node:path"

const dist = process.env.PICORUBY_WASM
const [script, ...args] = process.argv.slice(2)
const lib = (process.env.RUBYLIB || "").split(":").filter(d => d && existsSync(d)).map(d => resolve(d))
const out = [[], []]
const flush = () => out.forEach((bytes, i) => bytes.length && writeSync(i + 1, Buffer.from(bytes.splice(0))))
const vm = await (await import(join(dist, "picoruby.js"))).default({
  // 1 byte ずつ受ける。print で受けると、改行の無い最後の行が出てこない
  stdout: byte => out[0].push(byte),
  stderr: byte => out[1].push(byte),
  // 配布物は .wasm を fetch で読むが、Node.js の fetch は file を読まない
  instantiateWasm: (imports, done) => {
    WebAssembly.instantiate(readFileSync(join(dist, "picoruby.wasm")), imports).then(r => done(r.instance, r.module))
    return {}
  }
})
const copy = path => {
  if (statSync(path).isDirectory()) {
    vm.FS.mkdirTree(path)
    readdirSync(path).filter(n => !n.startsWith(".")).forEach(n => copy(join(path, n)))
  } else {
    vm.FS.mkdirTree(dirname(path))
    vm.FS.writeFile(path, readFileSync(path))
  }
}
const main = resolve(script)
for (const path of [main, ...lib, process.env.PICO_PICOTEST]) if (path) copy(path)
const q = s => "'" + s.replace(/[\\']/g, c => "\\" + c) + "'"
// 例外を受けないと、wasm の VM は終わらずに待ち続ける
const boot = Object.entries(process.env).map(([k, v]) => `ENV[${q(k)}]=${q(v)};`).join("") +
  `ARGV.replace([${args.map(q)}]) rescue Object.const_set(:ARGV,[${args.map(q)}]);` +
  `$0=${q(main)};` +
  `$LOAD_PATH.concat([${lib.map(q)}]);begin;load ${q(main)};rescue Exception=>e;$stderr.puts "#{e.class}: #{e.message}",e.backtrace;exit 1;end;exit 0`
try {
  vm._picorb_init()
  if (vm.ccall("picorb_create_task_with_filename", "number", ["string", "string"], [boot, "boot"])) throw new Error("boot")
  while (vm._mrb_run_step_status() >= 0) {
    vm._mrb_tick_wasm()
    flush()
    await new Promise(r => setImmediate(r))
  }
} catch (e) {
  if (e.name !== "ExitStatus") throw e
  flush()
  process.exit(e.status)
}
process.exit(1)
