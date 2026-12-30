// Shared by the management pages. No libraries, so the pages work without internet access.
"use strict";
const $ = (selector) => document.querySelector(selector);

// Text is always added as text, never as HTML
function h(tag, props, ...children) {
    const element = document.createElement(tag);
    for (const [name, value] of Object.entries(props || {})) {
        name in element ? element[name] = value : element.setAttribute(name, value);
    }
    element.append(...children);
    return element;
}

// GET, or POST when there is data. Throws with a message worth showing.
async function api(url, data) {
    let response;
    try {
        response = await fetch("cgi-bin/" + url, data && { method: "POST", body: new URLSearchParams(data) });
    } catch {
        throw new Error("Could not reach the server");
    }
    if (response.status == 401) {
        location.href = "cgi-bin/login.py";
        return new Promise(() => {});  // the page is about to change
    }
    const text = await response.text();
    if (!response.ok || text.startsWith("Error")) {
        throw new Error(response.ok ? text.replace(/^Error: /, "").trim() : `The server answered ${response.status}`);
    }
    return text;
}

let toastTimer;
function toast(message, bad) {
    clearTimeout(toastTimer);
    $("#toast").className = bad ? "bad" : "";
    $("#toast").textContent = message;
    toastTimer = setTimeout(() => $("#toast").textContent = "", bad ? 8000 : 3000);
}
// Wraps an action so that a failure is always shown
const run = (action) => (...args) => Promise.resolve(action(...args)).catch((error) => toast(error.message, true));

function ask(question, yes) {
    return new Promise((resolve) => {
        const dialog = h("dialog", { "aria-labelledby": "question" },
            h("form", { method: "dialog" },
                h("p", { id: "question", className: "note" }, question),
                h("div", { className: "row" },
                    h("button", { value: "yes", className: "primary" }, yes),
                    h("button", { value: "", autofocus: true }, "Cancel"))));
        dialog.addEventListener("close", () => {
            dialog.remove();
            resolve(dialog.returnValue == "yes");
        });
        document.body.append(dialog);
        dialog.showModal();
    });
}

async function copy(text) {
    if (navigator.clipboard) {
        await navigator.clipboard.writeText(text);
    } else {
        // Browsers only offer navigator.clipboard on HTTPS and localhost
        const box = h("textarea", { value: text });
        document.body.append(box);
        box.select();
        const copied = document.execCommand("copy");
        box.remove();
        if (!copied) throw new Error("Could not copy");
    }
    toast("Copied");
}

const KEYWORDS = "False None True and as assert async await break case class continue def del elif else except finally for from global if import in is lambda match nonlocal not or pass raise return try while with yield";
const TOKENS = new RegExp([
    /(?<comment>#.*)/,
    /(?<string>\b[rbfu]{1,2}(?=["'])(?:"""[^]*?(?:"""|$)|'''[^]*?(?:'''|$)|"(?:\\[^]|[^"\\\n])*"?|'(?:\\[^]|[^'\\\n])*'?)|"""[^]*?(?:"""|$)|'''[^]*?(?:'''|$)|"(?:\\[^]|[^"\\\n])*"?|'(?:\\[^]|[^'\\\n])*'?)/,
    /(?<name>(?<=\b(?:def|class)\s+)\w+|(?<=^\s*)@[\w.]+)/,
    new RegExp(`(?<keyword>\\b(?:${KEYWORDS.replaceAll(" ", "|")})\\b)`),
    /(?<number>\b\d[\w.]*)/,
].map((part) => part.source).join("|"), "gim");
// shortcut: colours the whole text each time, slow above roughly 10,000 lines
function highlight(code) {
    const escape = (text) => text.replace(/&/g, "&amp;").replace(/</g, "&lt;");
    let html = "", end = 0;
    for (const match of code.matchAll(TOKENS)) {
        const kind = Object.keys(match.groups).find((name) => match.groups[name] !== undefined);
        html += escape(code.slice(end, match.index)) + `<span class="t-${kind}">${escape(match[0])}</span>`;
        end = match.index + match[0].length;
    }
    return html + escape(code.slice(end));
}
const lineNumbers = (code) => code.split("\n").map((_, i) => i + 1).join("\n");

document.addEventListener("DOMContentLoaded", () => {
    const here = location.pathname.split("/").pop() || "index.html";
    const pages = { "index.html": "Script Editor", "cron.html": "Cron Editor", "logs.html": "Log Viewer",
        "healthcheck.html": "Health Check", "about.html": "About" };
    const links = Object.entries(pages).map(([href, name]) =>
        h("a", { href, ...(href == here && { "aria-current": "page" }) }, name));
    const logout = run(async () => {
        await api("login.py", { logout: 1 });
        location.href = "cgi-bin/login.py";
    });
    document.body.prepend(h("header", { className: "bar" },
        h("div", { className: "brand" }, h("img", { src: "favicon.svg", alt: "", width: 40, height: 40 }), "PythonCGI"),
        h("nav", { "aria-label": "Pages" }, ...links, h("button", { type: "button", onclick: logout }, "Log out"))));
    document.body.append(h("div", { id: "toast", role: "status" }));
});
