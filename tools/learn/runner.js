// One disposable worker. Only this bridge sees the trusted module's memory.
// The guest imports its checked Gaut function directly, with no shared memory.
"use strict";
const encode = new TextEncoder();
const decode = new TextDecoder("utf-8", {ignoreBOM: true});

function run(compiler, source, input) {
  const halt = {};
  function op(a, b, c, id) {
    if (id === 66n) { halt.value = a; throw halt; }
    if (id === 65n) return host.log(a, b, c);
    throw new Error("Unexpected compiler effect");
  }
  const module = compiler instanceof WebAssembly.Module ? compiler : new WebAssembly.Module(compiler);
  const host = new WebAssembly.Instance(module, {g: {op}}).exports;
  const bytes = new Uint8Array(host.memory.buffer);
  const data = new DataView(bytes.buffer);
  const read = at => data.getUint32(at, true);
  const text = (at, size) => decode.decode(bytes.subarray(at, at + size));
  function put(at, value) {
    const {read, written} = encode.encodeInto(value, bytes.subarray(at, at + 65536));
    return read === value.length ? written : 65537;
  }
  data.setUint32(4168, source.length, true);
  data.setUint32(4136, put(1179648, source), true);
  data.setUint32(4096, put(1245184, input), true);

  let phase = "compile";
  let value, result;
  try {
    const size = Number(host.main());
    const program = new WebAssembly.Module(bytes.subarray(1310720, 1310720 + size));
    host.start();
    phase = "runtime";
    value = new WebAssembly.Instance(program, {g: {op: host.op}}).exports.main();
  } catch (error) {
    if (error !== halt) throw error;
    if (phase === "compile" || read(4120)) {
      const message = text(1310720, Number(host.message()));
      result = {ok: false, phase, message, line: read(4152), column: read(4160)};
    } else value = halt.value;
  }
  result ??= {ok: true, value: BigInt.asUintN(64, value).toString()};
  // A UTF-8 sequence can span multiple writes.
  return {...result, stdout: text(1048576, read(4104)), stderr: text(1114112, read(4112))};
}

self.onmessage = ({data: {compiler, source, input = ""}}) => {
  try { self.postMessage(run(compiler, source, input)); }
  catch {
    self.postMessage({ok: false, phase: "internal", stdout: "", stderr: "",
      message: "브라우저에서 WebAssembly 프로그램을 실행할 수 없습니다."});
  }
};
