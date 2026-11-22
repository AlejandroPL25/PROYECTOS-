// ====== SEGURIDAD Y SESIÓN ======
async function renovarSesionSilenciosa() {
    const refreshToken = localStorage.getItem('refresh_token');
    if (!refreshToken) return false;
    try {
        const response = await fetch('/api/refresh', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ refresh_token: refreshToken })
        });
        if (response.ok) {
            const data = await response.json();
            localStorage.setItem('access_token', data.access_token);
            return true;
        }
    } catch (e) {
        console.error("❌ Error de seguridad al renovar token");
    }
    return false;
}

async function verificarSeguridad() {
    const accessToken = localStorage.getItem('access_token');
    const appWrapper = document.getElementById('contenido-principal');
    
    if (!accessToken) {
        window.location.href = "/login";
        return;
    }
    
    try {
        const payload = JSON.parse(atob(accessToken.split('.')[1]));
        const ahora = Math.floor(Date.now() / 1000);
        
        if (ahora < payload.exp) {
            if(appWrapper) appWrapper.style.opacity = "1";
        } else {
            const renovado = await renovarSesionSilenciosa();
            if (renovado) {
                if(appWrapper) appWrapper.style.opacity = "1";
            } else {
                cerrarSesion();
            }
        }
    } catch (e) {
        window.location.href = "/login";
    }
}

function cerrarSesion() {
    localStorage.removeItem('access_token');
    localStorage.removeItem('refresh_token');
    window.location.href = "/logout";
}

// Ejecutar verificación al cargar y mantener ciclo cada 5 segundos
verificarSeguridad();
setInterval(verificarSeguridad, 5000);


// ====== FILTRO DE BÚSQUEDA (TABLA ESCRITORIO Y TARJETAS MÓVIL) ======
document.addEventListener('DOMContentLoaded', function() {
    const searchInput = document.querySelector('input[name="q"]');
    const desktopRows = document.querySelectorAll('tr.order-row');
    const mobileCards = document.querySelectorAll('.mobile-order-card');

    function aplicarFiltro() {
        const term = searchInput.value.toLowerCase().trim();

        // Filtrar filas de Escritorio
        desktopRows.forEach(row => {
            const text = row.textContent.toLowerCase();
            const isOld = row.classList.contains('old-order');
            
            if (term === '') {
                isOld ? row.classList.add('d-none') : row.classList.remove('d-none');
            } else {
                text.includes(term) ? row.classList.remove('d-none') : row.classList.add('d-none');
            }
        });

        // Filtrar tarjetas Móviles
        mobileCards.forEach(card => {
            const text = card.textContent.toLowerCase();
            const isOld = card.classList.contains('old-order');
            
            if (term === '') {
                isOld ? card.classList.add('d-none') : card.classList.remove('d-none');
            } else {
                text.includes(term) ? card.classList.remove('d-none') : card.classList.add('d-none');
            }
        });
    }

    if (searchInput) {
        searchInput.addEventListener('keyup', function(e) {
            aplicarFiltro();
            if (e.key === 'Enter') e.preventDefault();
        });
        aplicarFiltro();
    }

    // Evitar que el submit de un formulario reinicie la pantalla
    const searchForm = document.querySelector('form[role="search"]');
    if (searchForm) searchForm.addEventListener('submit', e => e.preventDefault());
});


// ====== CAMBIO DE COLOR DINÁMICO (NAVBAR + TEXTO ENCABEZADO TABLA) ======
document.addEventListener("DOMContentLoaded", function() {
    const colorPicker = document.getElementById('colorPickerMenu');

    function aplicarColorTheme(color) {
    const menuOperador = document.getElementById('menuOperador');
    const tablaEncabezado = document.getElementById('tablaEncabezado');

    // 1. Cambia el fondo del navbar superior
    if (menuOperador) {
        menuOperador.style.setProperty('background-color', color, 'important');
    }

    // 2. Cambia el FONDO de la barra del encabezado y fuerza letras BLANCAS
    if (tablaEncabezado) {
        const thElements = tablaEncabezado.querySelectorAll('th');
        thElements.forEach(th => {
            th.style.setProperty('background-color', color, 'important');
            th.style.setProperty('color', '#ffffff', 'important');
        });
    }
}

    // Cargar color guardado en el navegador
    const savedColor = localStorage.getItem('colorMenuPersonalizado');
    if (savedColor) {
        aplicarColorTheme(savedColor);
        if (colorPicker) {
            colorPicker.value = savedColor;
        }
    } else if (colorPicker) {
        aplicarColorTheme(colorPicker.value);
    }

    // Escuchar cambios en tiempo real desde la paleta de colores
    if (colorPicker) {
        colorPicker.addEventListener('input', function() {
            const newColor = this.value;
            aplicarColorTheme(newColor);
            localStorage.setItem('colorMenuPersonalizado', newColor);
        });
    }
});


// ====== SERVICE WORKER ======
if ('serviceWorker' in navigator) {
    window.addEventListener('load', () => {
        navigator.serviceWorker.register('../static/js/sw.js')
        .catch(error => console.log('Error al registrar Service Worker:', error));
    });
}