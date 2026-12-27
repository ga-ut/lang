// Browser handles, DOM text and unbounded draft strings stay on this side.
// The editor module runs only our code. Each user run gets a new worker.
(() => {
  "use strict";
  const id = name => document.getElementById(name);
  const text = (name, value) => { id(name).textContent = value; };
  const select = id("sample"), code = id("source"), stdin = id("stdin");
  const paint = id("paint"), lines = id("lines"), bits = id("bits");
  const button = id("run"), pick = id("input-toggle"), panel = id("input-panel");
  const drafts = [], tags = ["", "em", "i", "b", "span", "mark"];
  const sample = () => BigInt(select.selectedIndex);
  const decoder = new TextDecoder();
  const read = (start, end) => decoder.decode(bytes.subarray(start, end));
  let ui, bytes, ranges, control, limit, compiler, job, issue, noticeTimer;
  button.querySelector("kbd").textContent = /Mac|iPhone|iPad/.test(navigator.platform) ? "⌘ ↵" : "Ctrl ↵";

  function embedded(name) {
    const data = id(name).textContent.trim();
    if (Uint8Array.fromBase64) return Uint8Array.fromBase64(data);
    const raw = atob(data), array = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; i++) array[i] = raw.charCodeAt(i);
    return array;
  }
  function initialize() {
    const module = new WebAssembly.Module(embedded("gaut-editor"));
    ui = new WebAssembly.Instance(module, {g: {op() { throw new Error("Unexpected editor effect"); }}}).exports;
    bytes = new Uint8Array(ui.memory.buffer);
    ranges = new Uint16Array(bytes.buffer, 32768);
    control = new Uint32Array(bytes.buffer, 16388, 3);
    limit = Number(ui.main());
    for (let i = 63; i >= 0; i--) {
      const bit = document.createElement("span");
      bit.title = i + "번 비트";
      bit.setAttribute("aria-hidden", "true");
      bits.append(bit);
    }
  }
  function scrollCode() {
    lines.scrollTop = paint.scrollTop = code.scrollTop;
    paint.scrollLeft = code.scrollLeft;
  }
  function transfer(source, start, n) {
    for (let i = 0; i < n; i++) bytes[i] = Math.min(127, source.charCodeAt(start + i));
  }
  function cursor() {
    const end = code.selectionStart, source = code.value;
    for (let i = 0; i === 0 || i < end; i += limit) {
      const n = Math.min(end - i, limit);
      if (source.length > limit) transfer(source, i, n);
      ui.caret(BigInt(n), BigInt(i === 0));
    }
    text("cursor", "줄 " + control[1] + " · 열 " + control[2]);
  }
  function highlight() {
    const source = code.value;
    if (source.length <= limit) transfer(source, 0, source.length);
    const count = Number(ui.highlight(BigInt(source.length)));
    const content = document.createDocumentFragment();
    let end = 0;
    for (let i = 0; i < count * 4; i += 4) {
      const start = ranges[i], part = document.createElement(tags[ranges[i + 1]]);
      if (start > end) content.append(source.slice(end, start));
      end = ranges[i + 2];
      part.textContent = source.slice(start, end);
      content.append(part);
    }
    content.append(source.slice(end) + "\n");
    paint.replaceChildren(content);
    lines.textContent = read(163840, control[0]);
    scrollCode();
    cursor();
  }

  function view(label, state, result = {}) {
    text("status", label);
    id("status").dataset.state = state;
    button.classList.toggle("stop", state === "busy");
    button.querySelector("span").textContent = state === "busy" ? "중지" : "실행";
    issue = result.message ? result : null;
    id("success").hidden = !!issue;
    id("failure").hidden = !issue;
    if (issue) {
      text("failure-type", label);
      text("message", issue.message);
      id("locate").hidden = !issue.line;
      text("locate", issue.line ? issue.line + "행 " + issue.column + "열로 이동" : "");
    }
    const value = result.value;
    if (value) ui.format(BigInt(value));
    const binary = value && read(16400, 16464);
    text("decimal", value ?? "–");
    id("decimal").classList.toggle("long", value?.length > 10);
    text("hex", value ? read(16464, 16482) : "");
    bits.setAttribute("aria-label", value ? "64비트 " + binary : "실행 대기 중");
    for (let i = 0; i < bits.children.length; i++) {
      const node = bits.children[i], bit = binary?.[i] ?? "·";
      if (node.textContent !== bit) node.textContent = bit;
      node.classList.toggle("on", bit === "1");
    }
    text("stdout", result.stdout || "");
    id("error-output").hidden = !result.stderr;
    text("stderr", result.stderr || "");
  }
  function stop() {
    if (!job) return;
    clearTimeout(job.timer);
    job.worker.terminate();
    URL.revokeObjectURL(job.url);
    job = null;
  }
  function execute() {
    let url;
    try {
      compiler ??= new WebAssembly.Module(embedded("gaut-compiler"));
      url = URL.createObjectURL(new Blob([id("gaut-worker").textContent], {type: "text/javascript"}));
      const worker = new Worker(url);
      function done(result) {
        if (worker !== job?.worker) return;
        stop();
        const labels = {compile: "컴파일 오류", runtime: "실행 오류", timeout: "시간 초과"};
        view(result.ok ? "실행 완료" : labels[result.phase] || "실행 실패", result.ok ? "ok" : "fail", result);
      }
      const timer = setTimeout(() => done({
        phase: "timeout", message: "3초가 지나 실행을 멈췄습니다. 반복문의 종료 조건을 확인하세요."
      }), 3000);
      job = {worker, url, timer};
      view("실행 중", "busy");
      worker.onmessage = event => done(event.data);
      worker.onerror = () => done({message: "실행 환경을 시작하지 못했습니다. 브라우저에서 Web Worker와 WebAssembly를 사용할 수 있는지 확인하세요."});
      // One extra code unit lets the worker report overflow without copying a huge paste.
      const payload = {source: code.value, input: stdin.value.slice(0, 65537)};
      try { worker.postMessage({compiler, ...payload}); }
      catch (error) {
        if (error.name !== "DataCloneError") throw error;
        compiler = embedded("gaut-compiler");
        worker.postMessage({compiler, ...payload});
      }
    } catch {
      if (url && !job) URL.revokeObjectURL(url);
      stop();
      view("실행 실패", "fail", {message: "이 페이지에서 Web Worker를 시작할 수 없습니다. 최신 브라우저로 열어 주세요."});
    }
  }
  function update(action) {
    const auto = !select.selectedOptions[0].hasAttribute("data-manual");
    const next = ui.command(sample(), action, BigInt(auto), BigInt(!!job));
    stop();
    switch (next) {
      case 0n: return view("준비", "idle");
      case 1n: return view("수정됨", "idle");
      case 2n: return execute();
      case 3n: return view("입력 한도 초과", "fail", {message: "소스 코드는 UTF-8 기준 16 KiB까지 실행할 수 있습니다."});
      case 4n: return view("중지됨", "idle");
    }
  }
  function changed() {
    drafts[sample()] = [code.value, stdin.value];
    update(1n);
  }
  function setInput(open) {
    panel.hidden = !open;
    pick.setAttribute("aria-expanded", String(open));
  }
  function load(name) {
    if (!ui) {
      try { initialize(); }
      catch {
        for (const field of [code, stdin, button, select, id("reset")]) field.disabled = true;
        return view("실행 실패", "fail", {message: "WebAssembly를 지원하는 브라우저가 필요합니다."});
      }
    }
    select.value = name;
    const input = select.selectedOptions[0].dataset.input;
    [code.value, stdin.value] = ui.draft(sample()) ? drafts[sample()] : [id("sample-" + name).textContent, input || ""];
    setInput(!!input || !!stdin.value);
    code.setSelectionRange(0, 0);
    code.scrollTop = code.scrollLeft = 0;
    highlight();
    update(0n);
  }
  button.onclick = () => update(2n);
  select.onchange = () => load(select.value);
  pick.onclick = () => { setInput(panel.hidden); if (!panel.hidden) stdin.focus(); };
  code.onscroll = scrollCode;
  code.oninput = () => { highlight(); changed(); };
  stdin.oninput = changed;
  document.onselectionchange = () => { if (document.activeElement === code) cursor(); };
  id("playground").onkeydown = event => {
    if (event.isComposing || !ui) return;
    if (event.key === "Enter" && (event.metaKey || event.ctrlKey)) {
      event.preventDefault();
      if (!event.repeat) update(2n);
    }
    if (event.target === code && event.key === "Tab" && !event.shiftKey && !event.ctrlKey && !event.metaKey) {
      event.preventDefault();
      code.setRangeText("  ", code.selectionStart, code.selectionEnd, "end");
      code.oninput();
    }
  };
  id("locate").onclick = () => {
    if (!issue?.line) return;
    const at = Number(ui.locate(BigInt(issue.line), BigInt(issue.column)));
    code.focus();
    code.setSelectionRange(at, at + 1);
    code.scrollTop = Math.max(0, (issue.line - 4) * parseFloat(getComputedStyle(code).lineHeight));
    scrollCode();
    cursor();
  };
  id("reset").onclick = () => {
    if (ui.draft(sample()) && !confirm("현재 예제의 수정 내용과 입력을 지우고 처음 상태로 되돌릴까요?")) return;
    ui.discard(sample());
    delete drafts[sample()];
    load(select.value);
  };
  id("copy").onclick = async () => {
    try { await navigator.clipboard.writeText(code.value); text("notice", "복사됨"); }
    catch { code.focus(); code.select(); text("notice", "선택한 코드를 복사하세요"); }
    clearTimeout(noticeTimer);
    noticeTimer = setTimeout(() => text("notice", ""), 2000);
  };
  id("save").onclick = () => {
    const link = document.createElement("a");
    link.href = URL.createObjectURL(new Blob([code.value], {type: "text/plain"}));
    link.download = "main.gaut";
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  };
  for (const link of document.querySelectorAll("[data-sample]")) link.onclick = () => load(link.dataset.sample);

  function route() {
    const show = location.hash === "#playground";
    document.body.classList.toggle("in-play", show);
    id("playground").hidden = !show;
    document.title = show ? "Playground · Gaut" : "Gaut 한국어 가이드";
    if (show) {
      document.querySelector(".play-link").setAttribute("aria-current", "page");
      if (!ui) load(select.value);
      window.scrollTo({top: 0, behavior: "instant"});
    } else {
      document.querySelector(".play-link").removeAttribute("aria-current");
      if (job) update(2n);
      id(location.hash.slice(1))?.scrollIntoView();
    }
  }
  window.addEventListener("hashchange", route);
  window.addEventListener("pagehide", () => { if (job) update(2n); });
  document.body.classList.add("interactive");
  route();
})();
