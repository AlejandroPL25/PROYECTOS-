document.addEventListener('DOMContentLoaded', () => {
    const loginForm = document.getElementById('loginForm');
    const togglePassword = document.getElementById('togglePassword');
    const passwordInput = document.getElementById('contrasena');
    const errorContainer = document.getElementById('js-error');
    const errorText = errorContainer.querySelector('.error-text');

    // ==========================================
    // Mostrar / Ocultar Contraseña (Ojo Custom 100% Funcional)
    // ==========================================
    if(togglePassword && passwordInput) {
        togglePassword.addEventListener('click', () => {
            // Evaluamos el tipo actual y lo cambiamos
            const isPassword = passwordInput.getAttribute('type') === 'password';
            const newType = isPassword ? 'text' : 'password';
            passwordInput.setAttribute('type', newType);
            
            // Actualizamos el icono del ojo (Awesome font)
            const icon = togglePassword.querySelector('i');
            if (newType === 'text') {
                icon.classList.replace('fa-eye', 'fa-eye-slash');
                icon.classList.add('text-blue-400'); // Resalta en azul al revelar
            } else {
                icon.classList.replace('fa-eye-slash', 'fa-eye');
                icon.classList.remove('text-blue-400'); // Vuelve al color gris
            }
            
            // Mantener el foco en el input para no romper la UX
            passwordInput.focus();
        });
    }

    // ==========================================
    // Lógica Fetch API para Submit
    // ==========================================
    if(loginForm) {
        loginForm.addEventListener('submit', async (e) => {
            e.preventDefault(); 
            
            const submitBtn = loginForm.querySelector('button[type="submit"]');
            const originalBtnContent = submitBtn.innerHTML;
            
            // Animación y Estado de Carga en el botón
            submitBtn.innerHTML = `
                <i class="fas fa-circle-notch fa-spin"></i>
                <span class="tracking-wide">Verificando...</span>
            `;
            submitBtn.disabled = true;
            submitBtn.classList.add('opacity-80', 'cursor-not-allowed');
            
            // Limpiar errores previos
            errorContainer.classList.add('hidden');
            errorContainer.classList.remove('animate-shake');

            const formData = new FormData(e.target);
            const data = Object.fromEntries(formData.entries());

            try {
                const response = await fetch('/login', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify(data)
                });

                if (response.ok) {
                    const result = await response.json();
                    
                    if(result.access_token) localStorage.setItem('access_token', result.access_token);
                    if(result.refresh_token) localStorage.setItem('refresh_token', result.refresh_token);
                    
                    // Botón en estado de éxito animado
                    submitBtn.classList.replace('bg-blue-600', 'bg-emerald-600');
                    submitBtn.classList.replace('hover:bg-blue-500', 'hover:bg-emerald-500');
                    submitBtn.classList.remove('shadow-[0_4px_15px_rgba(37,99,235,0.4)]', 'hover:shadow-[0_6px_25px_rgba(37,99,235,0.6)]');
                    submitBtn.classList.add('shadow-[0_0_20px_rgba(16,185,129,0.5)]');
                    
                    submitBtn.innerHTML = `
                        <i class="fas fa-check-circle animate-pulse"></i>
                        <span class="tracking-wide">Acceso Permitido</span>
                    `;
                    
                    setTimeout(() => {
                        window.location.href = result.redirect || '/dashboard';
                    }, 600);
                    
                } else {
                    throw new Error("El correo o la contraseña son incorrectos.");
                }
            } catch (error) {
                console.error("Error al iniciar sesión:", error);
                
                // Mostrar alerta
                errorText.textContent = error.message || "Fallo en la conexión con el servidor.";
                errorContainer.classList.remove('hidden');
                
                // Reiniciar animación reflow para que tiemble de nuevo si hay varios errores
                void errorContainer.offsetWidth; 
                errorContainer.classList.add('animate-shake');
                
                // Restaurar botón a normalidad
                submitBtn.innerHTML = originalBtnContent;
                submitBtn.disabled = false;
                submitBtn.classList.remove('opacity-80', 'cursor-not-allowed');
            }
        });
    }

    if ('serviceWorker' in navigator) {
        window.addEventListener('load', () => {
            navigator.serviceWorker.register('/static/js/sw.js')
                .then(reg => console.log('SW registrado con éxito.'))
                .catch(err => console.log('SW Error:', err));
        });
    }
});