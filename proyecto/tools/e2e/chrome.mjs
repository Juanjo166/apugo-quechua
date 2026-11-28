import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';

export async function until(label, find, timeout = 20_000) {
  const end = Date.now() + timeout;
  do {
    const value = await find();
    if (value) return value;
    await sleep(150);
  } while (Date.now() < end);
  throw new Error(`No se confirmo: ${label}`);
}

export async function launchChrome(executable, profile, origin) {
  const child = spawn(executable, ['--headless', '--disable-background-networking', '--no-first-run',
    '--remote-debugging-port=0', '--window-size=1600,1200', `--user-data-dir=${profile}`, origin],
  { stdio: 'ignore', windowsHide: true });
  let failure;
  child.on('error', error => { failure = error; });
  let socket;
  try {
    const port = await until('puerto de Chrome', () => {
      if (failure) throw failure;
      if (child.exitCode !== null) throw new Error('Chrome finalizo antes de abrir la app.');
      return readFile(join(profile, 'DevToolsActivePort'), 'utf8').then(s => s.split(/\r?\n/)[0], () => null);
    });
    const tab = await until('pestana Flutter', async () => {
      try {
        const response = await fetch(`http://127.0.0.1:${port}/json/list`, { signal: AbortSignal.timeout(2000) });
        return (await response.json()).find(t => t.type === 'page' && t.url.startsWith(origin));
      } catch { return null; }
    });
    socket = new WebSocket(tab.webSocketDebuggerUrl);
    await once(socket, 'open', { signal: AbortSignal.timeout(8000) });
    let id = 0;
    const pending = new Map();
    socket.addEventListener('message', event => {
      const { id, result, error } = JSON.parse(event.data);
      const done = pending.get(id);
      if (done) { pending.delete(id); done(error, result); }
    });
    const send = (method, params = {}) => new Promise((resolve, reject) => {
      const key = ++id;
      const timer = setTimeout(() => { pending.delete(key); reject(new Error(`Chrome: ${method} agoto el plazo`)); }, 8000);
      pending.set(key, (error, result) => {
        clearTimeout(timer);
        if (error) reject(new Error(`${method}: ${error.message}`));
        else resolve(result);
      });
      socket.send(JSON.stringify({ id: key, method, params }));
    });
    const tree = async () => (await send('Accessibility.getFullAXTree')).nodes.filter(n => !n.ignored && n.name?.value);
    const matches = (node, pattern) => pattern.test(node.name.value);
    const find = pattern => until(pattern.toString(), async () => (await tree()).find(n => n.backendDOMNodeId && matches(n, pattern)));
    const click = async pattern => {
      const node = await find(pattern);
      const { object } = await send('DOM.resolveNode', { backendNodeId: node.backendDOMNodeId });
      if (node.name.value === 'Enable accessibility') {
        await send('Runtime.callFunctionOn', { objectId: object.objectId, functionDeclaration: 'function () { this.click(); }' });
      } else {
        const { result: { value } } = await send('Runtime.callFunctionOn', {
          objectId: object.objectId, returnByValue: true,
          functionDeclaration: `function () {
            const node = this.nodeType === 1 ? this : this.parentElement;
            node.scrollIntoView({ block: 'nearest' });
            const r = node.getBoundingClientRect();
            return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
          }`,
        });
        for (const type of ['mousePressed', 'mouseReleased']) {
          await send('Input.dispatchMouseEvent', { type, ...value, button: 'left', clickCount: 1 });
        }
      }
      await sleep(340);
    };
    return {
      click, expect: find,
      async absent(pattern) { assert.ok(!(await tree()).some(n => matches(n, pattern)), `No se esperaba ${pattern}`); },
      async type(text) { await send('Input.insertText', { text }); },
      async scrollDown() { await send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: 820, y: 730, deltaX: 0, deltaY: 2300 }); await sleep(400); },
      async screenshot(file) {
        const { data } = await send('Page.captureScreenshot', { format: 'png' });
        await writeFile(file, Buffer.from(data, 'base64'));
      },
      close() { socket.close(); child.kill(); },
    };
  } catch (error) {
    socket?.close();
    child.kill();
    throw error;
  }
}
