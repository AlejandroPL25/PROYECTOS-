from flask import Blueprint, jsonify, render_template, request
from flask_login import login_required, current_user
from db.db import conectar_db, sp_todos, obtener_sucursal_admin
from datetime import datetime, timedelta

admin_estadistica = Blueprint('admin_estadistica', __name__, url_prefix='/admin')

@admin_estadistica.route('/reportes/estadisticas')
@login_required
def admin_estadisticas():
    conn = None
    try:
        # 1. FILTROS
        fecha_fin_dt = datetime.now()
        fecha_ini_dt = fecha_fin_dt - timedelta(days=30)

        f_inicio = request.args.get('inicio', fecha_ini_dt.strftime('%Y-%m-%d'))
        f_fin = request.args.get('fin', fecha_fin_dt.strftime('%Y-%m-%d'))
        op_id = int(request.args.get('operador_id', 0))
        tipo_grafica = request.args.get('tipo', 'volumen')

        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        # 2. OPERADORES (Muestra todos si es SuperAdmin, o filtra por sucursal)
        # El SP resuelve el caso 'TODAS' (SuperAdmin) y el filtro por sucursal
        lista_operadores = sp_todos(cursor, 'sp_listar_operadores_sucursal', [sucursal_del_admin.strip()])

        # VARIABLES LIMPIAS
        nombres, promedios, totales = [], [], []
        bultos_1, bultos_2_3, bultos_4_mas = [], [], []
        incidencias = []

        # 3. EFICIENCIA Y VOLUMEN
        if tipo_grafica in ['eficiencia', 'volumen']:
            cursor.callproc('sp_admin_reporte_tiempo', [f"{f_inicio} 00:00:00", f"{f_fin} 23:59:59", op_id, sucursal_del_admin])
            datos_raw = next(cursor.stored_results()).fetchall()

            nombres = [d['operador'] for d in datos_raw]
            promedios = [float(d['promedio_horas']) for d in datos_raw]
            totales = [d['pedidos_completados'] for d in datos_raw]

        # 4. DESGLOSE CAJAS 
        elif tipo_grafica == 'desglose_cajas':
            cursor.callproc('sp_admin_reporte_desglose_cajas', [f"{f_inicio} 00:00:00", f"{f_fin} 23:59:59", op_id, sucursal_del_admin])
            datos_raw = next(cursor.stored_results()).fetchall()

            for row in datos_raw:
                nombres.append(row['operador'])
                bultos_1.append(int(row['pedidos_1_bulto']))
                bultos_2_3.append(int(row['pedidos_2_3_bultos']))
                bultos_4_mas.append(int(row['pedidos_4_mas_bultos']))
                totales.append(int(row['pedidos_1_bulto']) + int(row['pedidos_2_3_bultos']) + int(row['pedidos_4_mas_bultos']))

        # 5. INCIDENCIAS (Operador, Tipo, Área)
        elif tipo_grafica == 'incidencias_operador':
            cursor.callproc('sp_admin_reporte_incidencias_operador', [f"{f_inicio} 00:00:00", f"{f_fin} 23:59:59", op_id, sucursal_del_admin])
            datos_raw = next(cursor.stored_results()).fetchall()
            nombres = [d['operador'] for d in datos_raw]
            incidencias = [int(d['total_incidencias']) for d in datos_raw]
            totales = incidencias

        elif tipo_grafica == 'incidencias_tipo':
            cursor.callproc('sp_admin_reporte_incidencias_tipo', [f"{f_inicio} 00:00:00", f"{f_fin} 23:59:59", op_id, sucursal_del_admin])
            datos_raw = next(cursor.stored_results()).fetchall()
            nombres = [d['tipo_normalizado'] for d in datos_raw]
            incidencias = [int(d['total']) for d in datos_raw]
            totales = incidencias

        elif tipo_grafica == 'incidencias_area':
            cursor.callproc('sp_admin_reporte_incidencias_area', [f"{f_inicio} 00:00:00", f"{f_fin} 23:59:59", op_id, sucursal_del_admin])
            datos_raw = next(cursor.stored_results()).fetchall()
            nombres = [d['area_responsable'] for d in datos_raw]
            incidencias = [int(d['total']) for d in datos_raw]
            totales = incidencias

        return render_template(
            'admin/admin_estadisticas.html',
            operadores=lista_operadores, nombres=nombres, promedios=promedios, totales=totales,
            bultos_1=bultos_1, bultos_2_3=bultos_2_3, bultos_4_mas=bultos_4_mas, incidencias=incidencias,
            f_inicio=f_inicio, f_fin=f_fin, op_id_sel=op_id, tipo_sel=tipo_grafica
        )

    except Exception as e:
        return f"Error en Dashboard: {str(e)}"
    finally:
        if conn:
            conn.close()

@admin_estadistica.route('/api/detalle_grafica', methods=['POST'])
@login_required
def api_detalle_grafica():
    data = request.get_json()
    tipo = data.get('tipo')
    etiqueta = data.get('etiqueta')
    inicio = data.get('inicio')
    fin = data.get('fin')
    op_id = data.get('operador_id', 0)
    
    page = int(data.get('page', 1))
    limit = 15
    offset = (page - 1) * limit

    conn = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        # --- NUEVO: OBTENER SUCURSAL DEL ADMIN ---
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)
        # -----------------------------------------
        
        f_inicio = f"{inicio} 00:00:00"
        f_fin = f"{fin} 23:59:59"
        
        if tipo == 'incidencias_operador':
            cursor.callproc('sp_admin_detalle_incidencias_operador', [f_inicio, f_fin, op_id, etiqueta, limit, offset, sucursal_del_admin])
        elif tipo == 'incidencias_tipo':
            cursor.callproc('sp_admin_detalle_incidencias_tipo', [f_inicio, f_fin, op_id, etiqueta, limit, offset, sucursal_del_admin])
        elif tipo == 'incidencias_area':
            cursor.callproc('sp_admin_detalle_incidencias_area', [f_inicio, f_fin, op_id, etiqueta, limit, offset, sucursal_del_admin])
        else:
            return jsonify({"error": "No soportado"}), 400
            
        resultados = next(cursor.stored_results()).fetchall()
        
        total_registros = resultados[0]['total_registros'] if resultados else 0
        total_pages = (total_registros + limit - 1) // limit

        return jsonify({
            "success": True, 
            "data": resultados,
            "total_pages": total_pages,
            "current_page": page
        })
        
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    finally:
        if conn:
            conn.close()