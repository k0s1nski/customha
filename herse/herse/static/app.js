"use strict";

const $ = (id) => document.getElementById(id);
let session = null;

async function chargerMachines() {
  const reponse = await fetch("api/hosts");
  const { hosts, public_key } = await reponse.json();
  $("cle").textContent = public_key;
  $("vide").hidden = hosts.length > 0;
  const liste = $("machines");
  liste.replaceChildren();
  for (const h of hosts) {
    const li = document.createElement("li");
    const bouton = document.createElement("button");
    bouton.className = "machine";
    bouton.type = "button";
    bouton.innerHTML = "<strong></strong><small></small>";
    bouton.querySelector("strong").textContent = h.name;
    bouton.querySelector("small").textContent = h.label;
    bouton.onclick = () => ouvrir(h);
    li.append(bouton);
    if (h.known) {
      const oublier = document.createElement("button");
      oublier.className = "oublier";
      oublier.type = "button";
      oublier.textContent = "Oublier l'empreinte";
      oublier.onclick = async () => {
        await fetch(`api/forget?host=${h.id}`, { method: "POST" });
        chargerMachines();
      };
      li.append(oublier);
    }
    liste.append(li);
  }
}

function ouvrir(h) {
  $("accueil").hidden = true;
  $("session").hidden = false;
  $("titre").textContent = `${h.name} · ${h.label}`;

  const term = new Terminal({ cursorBlink: true, fontSize: 14, convertEol: false });
  const fit = new FitAddon.FitAddon();
  term.loadAddon(fit);
  term.open($("terminal"));
  fit.fit();
  term.focus();

  const url = new URL(`ws?host=${h.id}&cols=${term.cols}&rows=${term.rows}`, location.href);
  url.protocol = location.protocol === "https:" ? "wss:" : "ws:";
  const ws = new WebSocket(url);
  ws.binaryType = "arraybuffer";
  const encodeur = new TextEncoder();

  ws.onmessage = (e) => {
    if (typeof e.data === "string") {
      const msg = JSON.parse(e.data);
      if (msg.type === "error") term.write(`\r\n\x1b[31m${msg.message}\x1b[0m\r\n`);
    } else {
      term.write(new Uint8Array(e.data));
    }
  };
  ws.onclose = () => term.write("\r\n\x1b[33m[Session terminée]\x1b[0m\r\n");
  term.onData((d) => ws.readyState === WebSocket.OPEN && ws.send(encodeur.encode(d)));
  term.onResize(({ cols, rows }) =>
    ws.readyState === WebSocket.OPEN && ws.send(JSON.stringify({ type: "resize", cols, rows })));

  const redimensionner = () => fit.fit();
  window.addEventListener("resize", redimensionner);
  session = { term, ws, redimensionner };
}

function fermer() {
  if (session) {
    window.removeEventListener("resize", session.redimensionner);
    session.ws.close();
    session.term.dispose();
    session = null;
  }
  $("session").hidden = true;
  $("accueil").hidden = false;
  chargerMachines();
}

$("retour").onclick = fermer;
$("copier").onclick = () => navigator.clipboard.writeText($("cle").textContent);
chargerMachines();
