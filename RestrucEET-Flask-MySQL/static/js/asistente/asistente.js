/* Asistente de ayuda con IA — widget de chat.
   Se carga solo en las pantallas internas (lo agrega el servidor con after_request).
   La conversación se guarda en sessionStorage para no perderla al cambiar de pantalla. */
(function () {
  "use strict";
  if (window.__rasisCargado) return;
  window.__rasisCargado = true;

  var LLAVE = "rasis:conversacion";
  var conversacion = leerConversacion();
  var enviando = false;
  var config = null;

  function leerConversacion() {
    try { return JSON.parse(sessionStorage.getItem(LLAVE)) || []; } catch (e) { return []; }
  }
  function guardarConversacion() {
    try { sessionStorage.setItem(LLAVE, JSON.stringify(conversacion.slice(-20))); } catch (e) { /* sin almacenamiento */ }
  }

  // Markdown mínimo y seguro: primero se escapa todo el HTML y después se aplican negritas, código y listas.
  function escapar(t) {
    return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
  }
  function formatear(texto) {
    var lineas = escapar(texto).split("\n"), html = "", lista = null;
    function cerrarLista() { if (lista) { html += "</" + lista + ">"; lista = null; } }
    lineas.forEach(function (l) {
      var num = l.match(/^\s*\d+[.)]\s+(.*)$/), vin = l.match(/^\s*[-*•]\s+(.*)$/);
      if (num || vin) {
        var tipo = num ? "ol" : "ul";
        if (lista !== tipo) { cerrarLista(); html += "<" + tipo + ">"; lista = tipo; }
        html += "<li>" + (num || vin)[1] + "</li>";
      } else {
        cerrarLista();
        if (l.trim()) html += "<p>" + l + "</p>";
      }
    });
    cerrarLista();
    return html.replace(/\*\*(.+?)\*\*/g, "<strong>$1</strong>").replace(/`([^`]+)`/g, "<code>$1</code>");
  }

  function el(tag, clase, texto) {
    var n = document.createElement(tag);
    if (clase) n.className = clase;
    if (texto) n.textContent = texto;
    return n;
  }

  // ---------------------------------------------------------------- interfaz
  var panel = el("section", "rasis-panel");
  panel.setAttribute("role", "dialog");
  panel.setAttribute("aria-label", "Asistente de ayuda");

  var encabezado = el("div", "rasis-encabezado");
  var titulos = el("div");
  titulos.appendChild(el("strong", null, "Asistente RestrucEET"));
  titulos.appendChild(el("small", null, "Pregúntame cómo usar el sistema"));
  var acciones = el("div", "rasis-acciones");
  var btnNueva = el("button", null, "↺");
  btnNueva.title = "Nueva conversación";
  var btnCerrar = el("button", null, "✕");
  btnCerrar.title = "Cerrar";
  acciones.appendChild(btnNueva);
  acciones.appendChild(btnCerrar);
  encabezado.appendChild(titulos);
  encabezado.appendChild(acciones);

  var mensajes = el("div", "rasis-mensajes");
  mensajes.setAttribute("aria-live", "polite");

  var entrada = el("form", "rasis-entrada");
  var caja = el("textarea");
  caja.rows = 1;
  caja.maxLength = 1000;
  caja.placeholder = "Escribe tu duda…";
  caja.setAttribute("aria-label", "Pregunta para el asistente");
  var btnEnviar = el("button", null, "Enviar");
  btnEnviar.type = "submit";
  entrada.appendChild(caja);
  entrada.appendChild(btnEnviar);

  var pie = el("div", "rasis-pie", "Respuestas generadas con IA; verifica los datos importantes.");

  panel.appendChild(encabezado);
  panel.appendChild(mensajes);
  panel.appendChild(entrada);
  panel.appendChild(pie);

  var boton = el("button", "rasis-boton", "?");
  boton.type = "button";
  boton.title = "Asistente de ayuda";
  boton.setAttribute("aria-label", "Abrir asistente de ayuda");

  // Lo que se escribe en el chat no debe llegar a los lectores de la pistola de escaneo de la página.
  ["keydown", "keypress", "keyup"].forEach(function (tipo) {
    panel.addEventListener(tipo, function (e) { e.stopPropagation(); });
  });

  function agregarMensaje(rol, texto, extraClase) {
    var clase = rol === "usuario" ? "rasis-usuario" : "rasis-asistente";
    var n = el("div", "rasis-msg " + clase + (extraClase ? " " + extraClase : ""));
    if (rol === "usuario") n.textContent = texto; else n.innerHTML = formatear(texto);
    mensajes.appendChild(n);
    mensajes.scrollTop = mensajes.scrollHeight;
    return n;
  }

  function bienvenida() {
    mensajes.innerHTML = "";
    var nombre = config && config.nombre ? " " + config.nombre : "";
    agregarMensaje("asistente", "¡Hola" + nombre + "! Soy el asistente de RestrucEET. Pregúntame cómo hacer algo en el " +
      "sistema o por el estado de un pedido (por ejemplo: **¿en qué paso va el pedido 90001?**).");
    if (config && config.sugerencias && config.sugerencias.length) {
      var sug = el("div", "rasis-sugerencias");
      config.sugerencias.forEach(function (s) {
        var b = el("button", null, s);
        b.type = "button";
        b.addEventListener("click", function () { enviar(s); });
        sug.appendChild(b);
      });
      mensajes.appendChild(sug);
    }
  }

  function pintarConversacion() {
    if (!conversacion.length) { bienvenida(); return; }
    mensajes.innerHTML = "";
    conversacion.forEach(function (m) { agregarMensaje(m.rol, m.texto); });
  }

  function abrir() {
    panel.classList.add("rasis-abierto");
    boton.setAttribute("aria-expanded", "true");
    if (!config) {
      fetch("/asistente/api/estado", { credentials: "same-origin" })
        .then(function (r) { return r.ok ? r.json() : null; })
        .then(function (c) { config = c || {}; pintarConversacion(); })
        .catch(function () { config = {}; pintarConversacion(); });
    } else {
      pintarConversacion();
    }
    setTimeout(function () { caja.focus(); }, 50);
  }
  function cerrar() {
    panel.classList.remove("rasis-abierto");
    boton.setAttribute("aria-expanded", "false");
  }

  function enviar(texto) {
    texto = (texto || "").trim();
    if (!texto || enviando) return;
    enviando = true;
    btnEnviar.disabled = true;
    var sug = mensajes.querySelector(".rasis-sugerencias");
    if (sug) sug.remove();

    var historial = conversacion.slice(-10);
    agregarMensaje("usuario", texto);
    conversacion.push({ rol: "usuario", texto: texto });
    guardarConversacion();
    caja.value = "";
    var pensando = agregarMensaje("asistente", "Buscando la respuesta…", "rasis-pensando");

    fetch("/asistente/api/preguntar", {
      method: "POST",
      credentials: "same-origin",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ mensaje: texto, historial: historial, pagina: location.pathname })
    })
      .then(function (r) { return r.json().catch(function () { return {}; }).then(function (d) { return { ok: r.ok, d: d }; }); })
      .then(function (res) {
        pensando.remove();
        if (res.ok && res.d.respuesta) {
          agregarMensaje("asistente", res.d.respuesta);
          conversacion.push({ rol: "asistente", texto: res.d.respuesta });
          guardarConversacion();
        } else {
          agregarMensaje("asistente", res.d.error || "No pude responder en este momento.", "rasis-error");
        }
      })
      .catch(function () {
        pensando.remove();
        agregarMensaje("asistente", "Sin conexión con el servidor. Revisa tu red e intenta de nuevo.", "rasis-error");
      })
      .then(function () {
        enviando = false;
        btnEnviar.disabled = false;
        caja.focus();
      });
  }

  boton.addEventListener("click", function () {
    panel.classList.contains("rasis-abierto") ? cerrar() : abrir();
  });
  btnCerrar.addEventListener("click", cerrar);
  btnNueva.addEventListener("click", function () {
    conversacion = [];
    guardarConversacion();
    bienvenida();
  });
  entrada.addEventListener("submit", function (e) { e.preventDefault(); enviar(caja.value); });
  caja.addEventListener("keydown", function (e) {
    if (e.key === "Enter" && !e.shiftKey) { e.preventDefault(); enviar(caja.value); }
    if (e.key === "Escape") cerrar();
  });

  function montar() {
    document.body.appendChild(panel);
    document.body.appendChild(boton);
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", montar); else montar();
})();
