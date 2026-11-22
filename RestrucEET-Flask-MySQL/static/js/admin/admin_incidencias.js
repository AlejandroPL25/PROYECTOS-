// MAGIA UI/UX: ANIMACIÓN EN CASCADA AL CARGAR LA TABLA
document.addEventListener("DOMContentLoaded", () => {
    
    // 1. Animamos el contenedor principal de la tabla
    const uiElements = document.querySelectorAll('.animate-ui');
    uiElements.forEach(el => {
        el.classList.add('animate-in');
    });

    // 2. Animamos cada fila de la tabla individualmente con retraso
    const tableRows = document.querySelectorAll('.animate-row');
    tableRows.forEach((row) => {
        // Leemos el orden inyectado por Jinja2
        const index = row.style.getPropertyValue('--anim-order') || 0;
        
        // Retraso de 0.08s por cada fila para un efecto de "persiana" rápido y elegante
        row.style.animationDelay = `${index * 0.08}s`;
        row.classList.add('animate-in');
    });

    // 3. Pequeño efecto visual para el buscador
    const searchInput = document.querySelector('input[name="q"]');
    const searchContainer = document.querySelector('.search-bar');
    
    if(searchInput && searchContainer) {
        searchInput.addEventListener('focus', () => {
            searchContainer.style.transform = 'scale(1.02)';
            searchContainer.style.transition = 'transform 0.3s ease, box-shadow 0.3s ease';
        });
        
        searchInput.addEventListener('blur', () => {
            searchContainer.style.transform = 'scale(1)';
        });
    }

});