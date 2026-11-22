function cerrarSesion() {
    localStorage.removeItem('access_token');
    localStorage.removeItem('refresh_token');
    window.location.href = "/logout";
}

// MAGIA UI/UX: ANIMACIONES AL CARGAR LA PÁGINA
document.addEventListener("DOMContentLoaded", () => {
    // 1. Animación escalonada (Staggered Animation) de las tarjetas
    const cards = document.querySelectorAll('.admin-card');
    
    cards.forEach((card, index) => {
        // Multiplicamos el índice por 0.15s para crear el retraso
        // Ej: Tarjeta 1 (0s), Tarjeta 2 (0.15s), Tarjeta 3 (0.30s)...
        card.style.animationDelay = `${index * 0.15}s`;
        
        // Le agregamos la clase que dispara la animación CSS
        card.classList.add('animate-card');
    });

    // 2. Efecto suave de aparición en el Hero Section (Opcional pero elegante)
    const heroText = document.querySelector('.hero-section h2');
    const heroSub = document.querySelector('.hero-section p');
    
    if(heroText && heroSub) {
        heroText.style.opacity = '0';
        heroSub.style.opacity = '0';
        heroText.style.transition = 'opacity 1s ease 0.3s';
        heroSub.style.transition = 'opacity 1s ease 0.6s';
        
        setTimeout(() => {
            heroText.style.opacity = '1';
            heroSub.style.opacity = '1';
        }, 100);
    }
});