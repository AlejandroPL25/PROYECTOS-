document.addEventListener("DOMContentLoaded", function() {
    const buscador = document.getElementById("buscador");

    if (buscador) {
        // 1. (Opcional pero recomendado) Poner el cursor al final del texto si ya hay una búsqueda activa
        if (buscador.value) {
            buscador.focus();
            buscador.setSelectionRange(buscador.value.length, buscador.value.length);
        }

        // 2. Escuchar la tecla Enter
        buscador.addEventListener("keypress", function(e) {
            if (e.key === "Enter" || e.keyCode === 13) {
                e.preventDefault(); // Evita envíos accidentales si está dentro de un <form>
                
                const query = buscador.value.trim();
                
                // Redirigimos mandando la búsqueda y forzando a regresar a la página 1
                window.location.href = `/admin/incidencias?q=${encodeURIComponent(query)}&page=1`;
            }
        });
    }
});