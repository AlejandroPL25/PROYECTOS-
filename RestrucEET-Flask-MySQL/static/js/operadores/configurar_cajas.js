document.addEventListener('DOMContentLoaded', function() {
    const formInicio = document.getElementById('formIniciarSurtido');
    const btnIniciar = document.getElementById('btnIniciar');

    if (formInicio && btnIniciar) {
        formInicio.addEventListener('submit', function() {
            // Deshabilitar el botón y mostrar estado de carga
            btnIniciar.disabled = true;
            btnIniciar.innerHTML = '<i class="bi bi-hourglass-split"></i> <span>Procesando...</span>';
            btnIniciar.style.opacity = '0.7';
            btnIniciar.style.cursor = 'not-allowed';
        });
    }
});