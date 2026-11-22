  // Función para renovar el token automáticamente
  async function renovarSesion() {
    const refreshToken = localStorage.getItem('refresh_token');
    if (!refreshToken) return;
    try {
        const response = await fetch('/api/refresh', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ refresh_token: refreshToken })
        });
        if (response.ok) {
            const data = await response.json();
            localStorage.setItem('access_token', data.access_token);
            console.log("✅ Sesión renovada automáticamente");
        } else {
            console.warn("⚠️ La sesión no pudo ser renovada");
        }
    } catch (error) {
        console.error("❌ Error de conexión al intentar renovar sesión");
    }
}
setInterval(renovarSesion, 10 * 60 * 1000); 
document.addEventListener("DOMContentLoaded", renovarSesion);