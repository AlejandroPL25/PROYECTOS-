# RestrucEET — Sistema de Empaque, Embarque y Tracking

Aplicación web para la operación de un centro de distribución: desde que un pedido llega al almacén
hasta que el cliente lo recibe. Cubre el surtido con escaneo de series, el armado de cajas y pallets,
las evidencias fotográficas, la asignación de envíos (paquetería o reparto local), el rastreo y los
reportes para administradores y vendedores.

> Proyecto desarrollado para uso interno y adaptado para portafolio: la marca, los clientes y los datos
> son ficticios, y la integración con el ERP de la empresa no forma parte de este repositorio.

## Qué hace

| Módulo | Usuarios | Funciones principales |
|---|---|---|
| **Surtido y empaque** | Operadores de almacén | Lista de pedidos por área, escaneo de UPC y números de serie (con detección de duplicados), cubicaje sugerido de cajas/pallets, validación por peso, fotos antes/después, etiquetas Zebra (ZPL) y packing slips en PDF, cronómetro con pausas |
| **Auditoría y resurtido** | Operadores / administradores | Auditoría de cantidades con alerta por correo al vendedor, solicitudes de reapertura de cajas con autorización, movimiento de series entre cajas |
| **Embarque y logística** | Administradores de logística | Asignación de paquetería o reparto local con chofer y unidad, vinculación de guías a cajas, consulta de tracking en paqueterías (Estafeta, Almex) y actualización automática de entregas |
| **Entregas** | Choferes | Búsqueda de la orden asignada, firma y fotos de entrega o incidencia desde el celular |
| **Panel de administración** | Administradores | Pedidos por sucursal, evidencias, incidencias, reportes de tiempos y productividad, ranking de operadores (podio) |
| **Portal de vendedores** | Vendedores | Buscador de órdenes con línea de tiempo del pedido, contenido por caja, series, evidencias, incidencias y exportación a Excel |
| **E-commerce** | Administradores de e-commerce | Pedidos de tiendas en línea agrupados por canal |
| **Asistente de ayuda con IA** | Todos los usuarios internos | Chat dentro de cada pantalla que explica cómo usar el sistema y consulta en qué paso va un pedido, respetando rol y sucursal ([detalle](#asistente-de-ayuda-con-ia)) |

## Stack

- **Backend:** Python 3.11+, Flask (blueprints por módulo), Flask-Login, JWT con refresh tokens cifrados (Fernet), Waitress
- **Base de datos:** MySQL 8 — toda la lógica de acceso a datos vive en **procedimientos almacenados**
- **Frontend:** plantillas Jinja2, Bootstrap 5 / Tailwind, JavaScript sin framework
- **Documentos:** WeasyPrint y wkhtmltopdf (PDF), QR, etiquetas ZPL para impresoras Zebra, OpenPyXL (Excel)
- **Integraciones:** APIs de rastreo de paqueterías, SMTP para alertas
- **IA:** API de Claude (Anthropic) con *tool use* y *prompt caching* para el asistente de ayuda

## Arquitectura

```mermaid
flowchart TB
    subgraph Clientes
        A[Navegador<br/>admins / operadores / vendedores]
        B[Celular del chofer]
    end
    subgraph Flask[Aplicación Flask]
        R[Blueprints<br/>admin · operadores · embarque · choferes · vendedores]
        H[db/db.py<br/>sp_uno / sp_todos]
    end
    subgraph MySQL
        SP[Procedimientos almacenados<br/>triggers y eventos]
        T[(Tablas)]
    end
    P[APIs de paqueterías]
    Z[Impresoras Zebra]

    A --> R
    B --> R
    R --> H
    H --> SP
    SP --> T
    R --> P
    R --> Z
```

### Acceso a datos

La aplicación no arma SQL en el código: todas las lecturas y escrituras pasan por procedimientos
almacenados (más de 200, en `db/Procedures/`, uno por archivo).

```python
from db.db import sp_uno, sp_todos

pedido   = sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [orden])
entregas = sp_todos(cursor, 'sp_listar_entregas_sucursal', [sucursal])
```

- `sp_todos` / `sp_uno` consumen todos los result sets del SP para dejar la conexión limpia.
- Los filtros opcionales se mandan como `NULL` y el SP los ignora; las reglas de negocio
  (p. ej. qué pedidos ve cada sucursal) viven dentro del SP, no concatenadas en Python.
- Las listas de valores (series a validar, ids de cajas) viajan como arreglo JSON y el SP las
  expande con `JSON_TABLE`, en lugar de construir un `IN (...)` dinámico.

### Seguridad

- Contraseñas con hash (`werkzeug.security`, scrypt); la verificación se hace en la aplicación y
  el SP solo busca al usuario activo por correo. El tiempo de respuesta no revela si un correo existe.
- Consultas siempre parametrizadas vía procedimientos almacenados.
- Credenciales y llaves solo por variables de entorno (`.env.example` documenta todas).
- Refresh tokens cifrados en la base de datos.

## Asistente de ayuda con IA

Cada pantalla interna muestra un botón **?** que abre un chat. Operadores, choferes y administradores
preguntan en lenguaje natural ("¿por qué no puedo surtir?", "¿en qué paso va el 90001?") y reciben los
pasos exactos con los nombres de los botones del sistema.

```mermaid
flowchart LR
    U[Usuario en una pantalla] --> W[Widget JS]
    W -->|pregunta + pantalla actual| API["/asistente/api/preguntar"]
    API --> CTX[Contexto: rol y sucursal]
    CTX --> M[Motor de conversación]
    M -->|manual del rol + herramientas| C[API de Claude]
    C -->|tool_use| H[Herramientas de solo lectura]
    H -->|SPs con filtro de sucursal| DB[(MySQL)]
    H -->|tool_result| C
    C -->|respuesta| M
    M --> B[(Bitácora)]
    M --> W
```

- **Conocimiento por rol:** `routes/asistente/conocimiento/` tiene un manual para operador, chofer y
  administrador, escrito a partir del código real. Solo se envía el del rol de quien pregunta, y se
  marca con `cache_control` para reutilizarlo entre preguntas (menor costo y latencia).
- **Datos en vivo con *tool use*:** el modelo puede llamar `consultar_pedido`, `resumen_mis_pedidos`
  (operador) o `resumen_operacion` (admin). Cada herramienta ejecuta un procedimiento almacenado de
  solo lectura y traduce los indicadores del pedido al **siguiente paso** con la misma lógica que usa
  el sistema al presionar Surtir o Retomar.
- **Permisos:** las herramientas se filtran por rol; un chofer solo ve las órdenes que tiene
  asignadas y con menos campos; un administrador solo ve los pedidos de su sucursal. El asistente no
  modifica nada.
- **Seguridad:** límite de 8 preguntas por minuto por usuario, preguntas de hasta 1000 caracteres,
  los resultados de las herramientas se tratan como datos y no como instrucciones, y la respuesta se
  muestra escapando el HTML.
- **Bitácora:** cada pregunta queda registrada (`asistente_consultas`) y el administrador la consulta
  en *Ayuda y Capacitación* para detectar qué procesos generan más dudas.
- **Opcional:** sin `ANTHROPIC_API_KEY` el botón no aparece y el resto del sistema funciona igual. El
  modelo se configura con `ASISTENTE_MODELO` (por defecto `claude-haiku-5-5`).

## Estructura

```
├── main.py                 # App Flask, login, tokens y registro de blueprints
├── routes/
│   ├── admin/              # Panel, pedidos, evidencias, reportes, resurtidos, e-commerce
│   ├── operadores/         # Surtido, cajas, etiquetas, incidencias, podio
│   ├── embarque/           # Logística, envíos, tracking de paqueterías
│   ├── choferes/           # Entregas locales
│   ├── asistente/          # Asistente con IA: rutas, motor de conversación y manuales por rol
│   └── vendedores/         # Portal de seguimiento para vendedores
├── db/
│   ├── db.py               # Conexión y helpers de procedimientos almacenados
│   ├── esquema.sql         # Todas las tablas
│   ├── rutinas.sql         # Todos los SPs, triggers y eventos
│   ├── datos_demo.sql      # Datos ficticios para probar
│   ├── Tables/             # Un archivo por tabla
│   ├── Procedures/         # Un archivo por procedimiento / trigger / evento
│   └── migraciones/        # Migración de contraseñas a hash
├── templates/  static/     # Vistas Jinja2, CSS y JS por módulo
└── tests/                  # Pruebas de integración (pytest + MySQL)
```

## Cómo correrlo

Requisitos: Python 3.11+, MySQL 8.0+, [wkhtmltopdf](https://wkhtmltopdf.org/) y las librerías de
sistema de [WeasyPrint](https://doc.courtbouillon.org/weasyprint/stable/first_steps.html).

```bash
cd RestrucEET-Flask-MySQL

# 1. Dependencias
python -m venv venv && source venv/bin/activate      # en Windows: venv\Scripts\activate
pip install -r requirements.txt

# 2. Configuración
cp .env.example .env                                   # llenar DB_*, claves y demás

# 3. Base de datos (esquema, rutinas y datos de demostración)
mysql -u root -p -e "CREATE DATABASE restruceet"
mysql --default-character-set=utf8mb4 -u root -p restruceet < db/esquema.sql
mysql --default-character-set=utf8mb4 -u root -p restruceet < db/rutinas.sql
mysql --default-character-set=utf8mb4 -u root -p restruceet < db/datos_demo.sql

# 4. Servidor (http://localhost:8002)
python main.py
```

Usuarios de demostración (contraseña `Demo1234!`):

| Correo | Rol |
|---|---|
| `admin@demo.local` | Administrador general |
| `logistica@demo.local` | Logística / embarque |
| `ecommerce@demo.local` | E-commerce |
| `operador@demo.local` | Operador de almacén |
| `chofer@demo.local` | Chofer |

### Migrar una base existente a contraseñas con hash

```bash
mysql -u root -p restruceet < db/migraciones/001_contrasenas_hash.sql
python -m db.migraciones.hashear_contrasenas
```

## Pruebas

Pruebas de integración contra MySQL real: se crea una base temporal con el esquema, las rutinas y los
datos demo, y se borra al terminar.

```bash
pip install pytest
TEST_DB_PASSWORD=<password de root> pytest
```

Cubren los procedimientos almacenados (filtros por sucursal, búsqueda de tracking, validación de
series, escrituras), el login con hash y la redirección por rol, que las pantallas principales y
los PDFs se generen sin errores, y el asistente de IA con un cliente simulado (sin gastar créditos):
llamadas a herramientas, restricciones por rol y sucursal, límite de uso, bitácora e inyección del widget.
