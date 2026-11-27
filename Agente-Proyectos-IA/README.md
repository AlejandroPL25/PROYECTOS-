# Agente de proyectos con IA

Un agente para Claude que trabaja como mi socio técnico: recibe un proyecto de cualquier tipo
(web, móvil, datos, videojuegos, automatización o escolar) y lo lleva de la idea a la entrega con
**mi stack real y mi forma de trabajar**, documentado y probado.

El agente es un solo archivo de instrucciones, [`SKILL.md`](SKILL.md), escrito como una skill de
Claude. También funciona como instrucciones de sistema en cualquier otro modelo de lenguaje.

## Por qué lo hice

Las herramientas de IA dan respuestas genéricas si no tienen contexto. Quería que la IA trabajara
con las mismas decisiones que tomo yo en mis proyectos reales (por ejemplo, en
[RestrucEET](../RestrucEET-Flask-MySQL)), sin repetirle cada vez cómo hago las cosas: qué stack uso,
cómo organizo una base de datos, cómo pruebo y cómo entrego.

## Cómo está diseñado el prompt

| Decisión | Para qué sirve |
|---|---|
| **Inventario de habilidades con nivel real** | El agente parte de lo que sé hacer y de dónde lo apliqué. Si un proyecto pide otra tecnología, lo dice y la marca como "aprendida en este proyecto" en lugar de inventar experiencia. |
| **Flujo fijo en 5 fases** | Entender → Diseñar → Construir → Verificar → Entregar. Evita que la IA empiece a escribir código antes de tener alcance, arquitectura y modelo de datos. |
| **Convenciones técnicas explícitas** | Reglas concretas aprendidas en producción (acceso a datos solo por procedimientos almacenados, secretos en `.env`, contraseñas con hash, intercalación fija en MySQL, esquema reproducible). Son instrucciones verificables, no adjetivos como "código de calidad". |
| **"No se entrega nada sin probar"** | Exige instalación desde cero, pruebas automatizadas y reportar lo que no se pudo probar. |
| **Modo reporte** | Estructura fija para reportes técnicos o escolares y dos registros de escritura (formal impersonal y mi voz personal). |
| **Reglas que no se rompen** | Honestidad técnica, no usar datos reales de empleadores en material público y pedir confirmación antes de acciones públicas o irreversibles. |
| **Formato de la primera respuesta** | Resumen, máximo 3 preguntas y una propuesta. La conversación arranca enfocada y sin rodeos. |

```mermaid
flowchart LR
    A[1. Entender<br/>resumen y supuestos] --> B[2. Diseñar<br/>alcance, arquitectura,<br/>modelo de datos, diagramas]
    B --> C[3. Construir<br/>con mis convenciones]
    C --> D[4. Verificar<br/>instalación limpia y pruebas]
    D --> E[5. Entregar<br/>código, README o reporte,<br/>versión de portafolio]
```

## Cómo usarlo

**En Claude:** agregar `SKILL.md` como skill personal y pedirla en cualquier chat:

> Usa mi agente de proyectos: necesito un sistema de citas para un consultorio dental, con
> recepcionista y doctores, que mande recordatorios por WhatsApp.

**En otro modelo:** pegar el contenido de `SKILL.md` (sin el encabezado `---`) como instrucciones de
sistema o al inicio de la conversación.

### Cómo responde (estructura)

1. **Entendí:** resumen del proyecto y supuestos (por ejemplo, "versión web responsiva, un
   consultorio, datos demo").
2. **Preguntas:** hasta 3, solo las que cambian el diseño (por ejemplo, "¿los recordatorios por
   WhatsApp requieren la API oficial o basta con un enlace `wa.me`?").
3. **Propuesta:** alcance de la v1, stack elegido con su justificación y plan por fases.

Después avanza fase por fase y entrega artefactos concretos: diagramas, esquema de base de datos,
código, pruebas y documentación.

## Archivos

```
Agente-Proyectos-IA/
├── SKILL.md     Instrucciones del agente (la skill)
└── README.md    Este documento
```
