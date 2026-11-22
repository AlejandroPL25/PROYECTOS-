function registrarIncidencia() {
  const data = {
    order_id: document.getElementById('order_id').value,
    tipo: document.getElementById('tipo').value,
    area: document.getElementById('area').value, 
    descripcion: document.getElementById('descripcion').value
  };

  if (!data.tipo || !data.area || !data.descripcion) {
    alert("Por favor complete todos los campos.");
    return;
  }

  // USAMOS EL PUENTE GLOBAL AQUÍ
  fetch(window.API_CONFIG.registrarIncidenciaUrl, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data)
  })
  .then(response => {
    if (!response.ok) throw new Error("Error en el servidor");
    return response.json();
  })
  .then(res => {
    if (res.success) {
      alert("Incidencia reportada correctamente.");
      // Redirige de vuelta a la pantalla de escaneo
      window.location.href = window.API_CONFIG.volverSurtidoUrl + "?order_id=" + data.order_id;
    } else {
      alert("Error: " + (res.error || "desconocido"));
    }
  })
  .catch(err => alert("Error al conectar con el servidor: " + err));
}