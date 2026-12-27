// Run from the repository root with a freshly generated local guide.
// Node is used only for these checks, never to build or serve the page.
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { Script } from 'node:vm'

const read = path => readFileSync(path, 'utf8')
const example = name => read(`gaut/examples/${name}.gaut`)
const lifetime = name => read(`tests/fixtures/fixed-memory-lifetime/${name}.gaut`)
const main = body => `fn main() { ${body} }`

const valid = [
  ['return42', example('return42'), 42],
  ['named words', 'const high = 0xffffffffffffffff; const low = 43; ' + main('return add(high, low);'), 42],
  ['escaped bytes', String.raw`const text = "#\\\"\n\r\t"; fn main() { return host.write(1, text, text.size); }`,
    6, '', '#\\"\n\r\t'],
  ['memory extents', 'const n = 8; const text = "🌱"; ' +
    main('memory a n; memory b text.size; store64(40, a); store32(2, b); return add(load64(a), load32(b));'), 42],
  ['empty string', 'const empty = ""; ' + main('return add(empty.size, load8(empty));'), 0],
  ['trailing zero', 'const text = "abc"; ' + main('return load8(add(text, text.size));'), 0],
  ['static read in loop', 'const letters = "ABC"; ' + main(`
    let i = 0;
    let total = 0;
    while load8(add(letters, i)) {
      total = add(total, load8(add(letters, i)));
      i = add(i, 1);
    }
    return total;`), 198],
  ['returned address', `
    const first = "hello";
    const second = "두 번째";
    fn main() {
      drop host.write(1, first, first.size);
      return host.write(2, pick(), second.size);
    }
    fn pick() { return second; }`, 10, '', 'hello', '두 번째'],
  ['branch', example('branch'), 42],
  ['loop', example('loop'), 55],
  ['memory', example('memory'), 42],
  ['caller-owned memory', lifetime('valid'), 0],
  ['max word', main('return 18446744073709551615;'), 0xffffffffffffffffn],
  ['overflow', main('return add(mul(0x8000000000000000, 2), sub(0, 3));'), 0xfffffffffffffffdn],
  ['unsigned shifts', main('return bitor(shl(1, 127), shr(0x8000000000000000, 127));'), 0x8000000000000001n],
  ['unsigned comparison', main('return lt(0, 0xffffffffffffffff);'), 1],
  ['bitwise', main('return bitxor(bitand(0x1234, 0xff), 0x1e);'), 42],
  ['nonzero high bits', main('let a = 0; if shl(1, 40) { a = 42; } return a;'), 42],
  ['loop starts with a call', `
    fn main() {
      let i = 0;
      while lt(i, limit()) { i = add(i, 1); }
      while zero() { i = add(i, 5); }
      return i;
    }
    fn limit() { return 3; }
    fn zero() { return 0; }`, 3],
  ['memory in a loop', main(`
    let i = 0;
    while lt(i, 4) {
      memory counter 8;
      if eq(i, 0) { store64(7, counter); }
      store64(add(load64(counter), 1), counter);
      i = add(i, 1);
    }
    return load64(counter);`), 11],
  ['nested blocks', main(`
    let i = 0; let total = 0;
    while lt(i, 3) {
      let j = 0;
      while lt(j, 2) {
        if eq(j, 0) { total = add(total, i); } else { total = add(total, 10); }
        j = add(j, 1);
      }
      i = add(i, 1);
    }
    return total;`), 33],
  ['left-to-right forward calls', `
    fn main() {
      memory x 8; store64(40, x);
      drop bump(x);
      return pair(bump(x), bump(x));
    }
    fn bump(p) { store64(add(1, load64(p)), p); return load64(p); }
    fn pair(a, b) { return add(mul(100, a), b); }`, 4243],
  ['widths and byte order', main(`
    memory buf 16;
    store64(0x0123456789abcdef, buf);
    store32(0x10000002a, add(buf, 8));
    store8(0x107, add(buf, 15));
    return add(load32(buf), add(load32(add(buf, 8)), load8(add(buf, 15))));`), 0x89abcdef + 49],
  ['virtual I/O', main(`
    memory buf 8;
    let n = host.read(0, buf, 8);
    drop host.write(1, buf, n);
    drop host.write(2, buf, 1);
    return n;`), 5, 'Gaut\n', 'Gaut\n', 'G'],
  ['exit', main('host.exit(9); return 0;'), 9],
  ['UTF-8 split across writes', main(`
    memory b 3;
    let n = host.read(0, b, 3);
    drop host.write(1, b, 1);
    drop host.write(1, add(b, 1), 2);
    return n;`), 3, '봄', '봄'],
]

// Compile these cases natively but never execute them.
const invalid = [
  ['syntax', main('return 42')],
  ['redeclaration', 'const a = 1; const a = 2; ' + main('return a;')],
  ['late declaration', main('return 1;') + ' const a = 1;'],
  ['inline string', main('return "test";')],
  ['numeric size', 'const n = 42; ' + main('return n.size;')],
  ['direct string store', 'const text = "x"; ' + main('store8(1, text); return 0;'), /상수에는 값을 쓸 수 없습니다/],
  ['indirect string store', 'const text = "x"; ' + main('return put(text);') +
    ' fn put(p) { store8(1, p); return 0; }', /상수에는 값을 쓸 수 없습니다/],
  ['indirect string input', 'const text = "x"; ' + main('return input(text);') +
    ' fn input(p) { return host.read(0, p, 1); }', /상수에는 값을 쓸 수 없습니다/],
  ['bad escape', String.raw`const str = "\z";` + main('return 0;')],
  ['unterminated string', 'const str = "oops; ' + main('return 1;')],
  ['early return', example('invalid_early_return')],
  ['arity', example('invalid_arity')],
  ['unresolved', main('return missing(1);')],
  ['indirect recursion', 'fn main() { return f(); } fn f() { return main(); }'],
  ['overflow literal', main('return 18446744073709551616;')],
  ['bounds', main('memory b 8; return load8(add(b, 8));')],
  ['alignment', main('memory b 16; return load64(add(b, 4));')],
  ['expired read', lifetime('read')],
  ['expired write', lifetime('write')],
  ['unused function still checked', main('return 42;') + ' fn unused() { return add(1); }'],
]

// The playground checks these program obligations at runtime.
const guarded = [
  ['uninitialized', main('memory b 8; store8(1, b); return load64(b);')],
  ['static store', 'const s = "a"; ' +
    main('memory b 8; store64(s, b); store8(1, load64(b)); return 0;'), /상수에는 값을 쓸 수 없습니다/],
  ['static input', 'const s = "a"; ' +
    main('memory b 8; store64(s, b); return host.read(0, load64(b), 1);'), /상수에는 값을 쓸 수 없습니다/],
  ['past terminator', 'const s = "a"; const t = "b"; ' +
    main('memory b 8; store64(s, b); return load8(add(load64(b), 2));'), /문자열 상수의 범위/],
  ['static transfer past end', 'const s = "a"; ' +
    main('memory b 8; store64(s, b); return host.write(1, load64(b), 3);'), /문자열 상수의 범위/],
  ['dynamic bounds', main('memory b 8; store8(8, b); return load8(add(b, load8(b)));')],
  ['dynamic alignment', main('memory b 16; store8(1, b); return load32(add(b, load8(b)));')],
  ['fresh memory on successive calls', `
    fn main() { drop f(1); return f(0); }
    fn f(write) { memory b 1; if write { store8(42, b); } return load8(b); }`],
  ['expired address read back from memory', `
    fn main() { memory saved 8; drop save(saved); return load8(load64(saved)); }
    fn save(p) { memory local 1; store8(42, local); store64(local, p); return 0; }`],
]

assert(process.argv[2], 'Usage: node tools/learn/test-play.mjs /path/to/index.html')
const html = read(process.argv[2])
const tables = [...html.matchAll(/<tbody>([\s\S]*?)<\/tbody>/g)]
assert.deepEqual(tables.map(match => match[1].match(/<tr>/g).length), [25, 8])
assert.match(tables[0][1], /<td>32<\/td><td>call<\/td><td>control<\/td><td>variable<\/td>/)
assert.match(tables[1][1], /<td>41<\/td><td>host\.write<\/td><td>3<\/td><td>1<\/td>/)
const sample = html.match(/<code id="sample-const">([\s\S]*?)<\/code>/)[1].replace('&#123;', '{')
valid.push(['Playground UTF-8 sample', sample, 14, '', '안녕, Gaut!\n'])
function embedded(id) {
  const match = html.match(new RegExp(`<script id="${id}"[^>]*>([\\s\\S]*?)</script>`))
  assert(match, `Missing ${id} script`)
  return match[1].trim()
}
const worker = embedded('gaut-worker')
assert.equal(html.split('<script>').length, 2, 'Install the editor exactly once')
assert(html.includes(read('tools/learn/play.js').trim()), 'Stale editor')
assert(worker === read('tools/learn/runner.js').trim(), 'Rebuild the guide with the current runner')
const compiler = Uint8Array.from(Buffer.from(embedded('gaut-compiler'), 'base64'))
assert(WebAssembly.validate(compiler), 'Expected a valid embedded WebAssembly compiler')
const wasm = new WebAssembly.Module(compiler)
assert.deepEqual(WebAssembly.Module.imports(wasm), [{module: 'g', name: 'op', kind: 'function'}])
assert.deepEqual(WebAssembly.Module.exports(wasm).map(item => item.name).sort(),
  ['log', 'main', 'memory', 'message', 'op', 'start'])

// Inspect both sides of the link, including guest functions with names
// identical to the trusted exports. They must not change its interface.
const host = new WebAssembly.Instance(wasm, {g: {op() { throw new Error('Unexpected compiler error') }}}).exports
assert.equal(host.memory.buffer.byteLength, 96 * 65536)
const probe = main('return op();') + ' fn op() { return 42; }'
new Uint8Array(host.memory.buffer, 1179648).set(new TextEncoder().encode(probe))
const view = new DataView(host.memory.buffer)
view.setUint32(4136, probe.length, true)
const guest = new WebAssembly.Module(new Uint8Array(host.memory.buffer, 1310720, Number(host.main())))
assert.deepEqual(WebAssembly.Module.imports(guest), [{module: 'g', name: 'op', kind: 'function'}])
assert.deepEqual(WebAssembly.Module.exports(guest), [{name: 'main', kind: 'function'}])
host.start()
assert.equal(new WebAssembly.Instance(guest, {g: {op: host.op}}).exports.main(), 42n)

const editorModule = new WebAssembly.Module(Buffer.from(embedded('gaut-editor'), 'base64'))
const ui = new WebAssembly.Instance(editorModule, {g: {op() { throw new Error('Unexpected editor effect') }}}).exports
const bytes = new Uint8Array(ui.memory.buffer)
const control = new DataView(bytes.buffer)
const text = (start, end) => new TextDecoder().decode(bytes.subarray(start, end))
assert.equal(bytes.length, 4 * 65536)
assert.equal(ui.main(), 16384n)
for (const word of [0n, 42n, 1n << 63n, (1n << 64n) - 1n]) {
  ui.format(word)
  assert.equal(text(16400, 16464), word.toString(2).padStart(64, '0'))
  assert.equal(text(16464, 16482), '0x' + word.toString(16).padStart(16, '0'))
}
const line = '# sample\nreturn add(0x2a, 12);'
bytes.set(new TextEncoder().encode(line))
const count = Number(ui.highlight(BigInt(line.length)))
assert.deepEqual(Array.from({length: count}, (_, i) => {
  const at = 32768 + 8 * i
  return [control.getUint16(at + 2, true), line.slice(control.getUint16(at, true), control.getUint32(at + 4, true))]
}), [[1, '# sample'], [3, 'return'], [4, 'add'], [2, '0x2a'], [2, '12']])
const declaration = String.raw`const s = "#\"한🌊";`
for (let i = 0; i < declaration.length; i++) bytes[i] = Math.min(declaration.charCodeAt(i), 127)
assert.equal(ui.highlight(BigInt(declaration.length)), 2n)
assert.equal(control.getUint16(32770, true), 3)
assert.equal(control.getUint16(32778, true), 5)
assert.equal(declaration.slice(control.getUint16(32776, true), control.getUint32(32780, true)), declaration.slice(10, -1))
bytes.set(new TextEncoder().encode(line))
ui.highlight(BigInt(line.length))
ui.caret(ui.locate(2n, 8n), 1n)
assert.deepEqual([control.getUint32(16392, true), control.getUint32(16396, true)], [2, 8])
assert.equal(ui.command(1n, 0n, 1n, 0n), 2n)
assert.equal(ui.command(1n, 1n, 1n, 1n), 1n)
assert.equal(ui.command(1n, 0n, 1n, 0n), 1n)
assert.equal(ui.command(1n, 2n, 1n, 1n), 4n)
ui.discard(1n)
assert.equal(ui.draft(1n), 0n)
bytes.fill(10, 0, 16384)
ui.highlight(16384n)
assert.equal(text(163840, control.getUint32(16388, true)), Array.from({length: 16385}, (_, i) => i + 1).join('\n'))
ui.highlight(16385n)
assert.equal(ui.command(0n, 2n, 0n, 0n), 3n)

const script = new Script(`${worker}\nself.onmessage({data: payload})`, {filename: 'gaut-worker.js'})
function run(source, input = '') {
  const replies = []
  script.runInNewContext({
    self: {postMessage: result => replies.push(result)},
    payload: {compiler, source, input}, TextEncoder, TextDecoder,
  }, {timeout: 5000})
  assert.equal(replies.length, 1, 'Expected one reply per run')
  return replies[0]
}

// Exact host limits and browser-only behavior, independent of native stdout.
const echo = main('memory b 65536; let n = host.read(0, b, 65536); return host.write(1, b, n);')
const full = '🌊'.repeat(16384)
assert.equal(run(echo, full).stdout, full)
assert.match(run(echo, full + '!').message, /표준 입력은 64 KiB/)
assert.equal(run(main('return 3;').padEnd(16384)).value, '3')
assert.match(run(' '.repeat(16385)).message, /16 KiB/)
const comment = run('fn main() {\n  # 한글\n}')
assert.match(comment.message, /ASCII/)
assert.deepEqual([comment.line, comment.column], [2, 5])
const withUtf8 = 'const text = "가🌊"; '
const exact = withUtf8 + main('return text.size;')
const padded = exact + ' '.repeat(16384 - Buffer.byteLength(exact))
assert.equal(run(padded).value, '7')
assert.match(run(padded + ' ').message, /16 KiB/)
const repeated = Array.from({length: 500}, (_, i) => `const s${i} = "${i}";`).join('\n')
assert.equal(run(repeated + main('return host.write(1, s499, s499.size);')).stdout, '499')
for (const [body, token] of [['return missing();', 'missing'], ['memory b 1; return load8(b);', 'load8']]) {
  const src = withUtf8 + main(body)
  const error = run(src)
  assert.deepEqual([error.line, error.column], [1, src.indexOf(token) + 1])
}
assert.match(run(main('return add(1);')).message, /add에 인수 2개가 필요합니다. 현재 1개입니다./)
assert.equal(run(main('memory b 917504; store8(13, add(b, 917503)); return load8(add(b, 917503));')).value, '13')
assert.equal(run(main('host.exit(0xffffffffffffffff); return 0;')).value, '18446744073709551615')
const partial = run(main('memory b 2; store8(65, b); drop host.write(2, b, 1); return load8(add(b, 1));'))
assert.equal(partial.phase, 'runtime')
assert.equal(partial.stderr, 'A')
assert.match(partial.message, /값을 쓰기 전에/)
const overflow = run(main('memory b 65536; let n = host.read(0,b,65536); drop host.write(1,b,n); return host.write(2,b,1);'), full)
assert.equal(overflow.stdout, full)
assert.equal(overflow.stderr, '')
assert.match(overflow.message, /합쳐 64 KiB/)
console.log('Trusted modules, guest imports, editor, diagnostic and stream boundaries passed')

const native = process.arch === 'arm64' && {darwin: './dist/gaut', linux: './dist/gaut-linux'}[process.platform]
const dir = mkdtempSync(join(tmpdir(), 'gaut-play-'))
function invoke(file, args, input = '') {
  const result = spawnSync(file, args, {input, timeout: 5000, encoding: 'utf8'})
  if (result.error) throw result.error
  assert.equal(result.signal, null, file)
  return result
}
function build(source) {
  writeFileSync(join(dir, 'test.gaut'), source)
  return invoke(native, ['build', join(dir, 'test.gaut'), join(dir, 'test')])
}
try {
  for (const [name, source, expected, input = '', stdout = '', stderr = ''] of valid) {
    const result = run(source, input)
    assert.equal(result.ok, true, `${name}: ${result.message}`)
    assert.equal(result.value, String(expected), name)
    assert.equal(result.stdout, stdout, name)
    assert.equal(result.stderr, stderr, name)
    if (native) {
      const built = build(source)
      assert.equal(built.status, 0, `${name}: ${built.stderr}`)
      const program = invoke(join(dir, 'test'), [], input)
      // A POSIX status carries only the low byte of the full word checked above.
      assert.equal(program.status, Number(BigInt(result.value) & 255n), name)
      assert.equal(program.stdout, stdout, name)
      assert.equal(program.stderr, stderr, name)
    }
  }
  for (const [phase, cases] of [['compile', invalid], ['runtime', guarded]]) {
    for (const [name, source, expectedMessage] of cases) {
      const result = run(source)
      assert.equal(result.ok, false, name)
      assert.equal(result.phase, phase, `${name}: ${result.message}`)
      assert(result.message && result.line > 0 && result.column > 0, name)
      if (expectedMessage) assert.match(result.message, expectedMessage, name)
      if (native && phase === 'compile') {
        const built = build(source)
        assert.notEqual(built.status, 0, name)
        const location = built.stderr.match(/test\.gaut:(\d+):(\d+):/)
        if (location) assert.deepEqual([result.line, result.column], location.slice(1).map(Number), name)
      }
    }
  }
  console.log(`Playground: ${valid.length} results, ${invalid.length} rejections, ${guarded.length} runtime checks`)
  console.log(native ? `Native comparisons: ${valid.length + invalid.length}` : 'Native comparisons skipped (requires AArch64 macOS or Linux)')
} finally {
  rmSync(dir, {recursive: true, force: true})
}
