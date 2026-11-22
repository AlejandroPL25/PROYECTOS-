from flask import Blueprint, render_template, request, jsonify, redirect, url_for
from flask_login import login_required, current_user
from db.db import conectar_db
from routes.extensions import cache

operador_incidencias = Blueprint('operador_incidencias', __name__, url_prefix='/operador')
@cache.cached(timeout=30, unless=lambda: request.method == 'POST')

@operador_incidencias.route('/api/registrar_incidencias', methods=['GET', 'POST'])
@login_required
def registrar_incidencias():
    order_id = request.values.get('order_id')
    error = None

    if not order_id:
        return redirect(url_for('operador.operador_menu'))

    if request.method == 'POST':
        tipo = request.form.get('tipo')
        area = request.form.get('area')
        descripcion = request.form.get('descripcion')
        id_operador = current_user.real_id  

        # Validamos solo los campos de la incidencia
        if not all([tipo, area, descripcion]):
            error = "Todos los campos son obligatorios"
            return render_template('operadores/registrarIncidencias.html', order_id=order_id, error=error)

        try:
            conn = conectar_db()
            cursor = conn.cursor()

            # 💡 ÚNICA ACCIÓN: Guardar el registro de lo que pasó
            cursor.callproc('sp_insertar_incidencia', [order_id, tipo, id_operador, area, descripcion])
            conn.commit()

        except Exception as e:
            if conn: conn.rollback()
            error = str(e)
            return render_template('operadores/registrarIncidencias.html', order_id=order_id, error=error)

        finally:
            if cursor: 
                try:
                    for _r in cursor.stored_results(): _r.fetchall()
                    cursor.close()
                except: pass
            if conn: conn.close()

        # Regresa al flujo de surtido sin haber cambiado el estatus
        return redirect(url_for('operador.insert_new_series', order_id=order_id))

    return render_template('operadores/registrarIncidencias.html', order_id=order_id, error=error)

# Ruta para registrar incidencias vía JS
@operador_incidencias.route('/api/registrar_incidencias_js', methods=['POST'])
@login_required
def registrar_incidencias_js():
    conn = None
    cursor = None
    try:
        data = request.get_json()
        order_id = int(data.get('order_id'))
        tipo = data.get('tipo')
        area = data.get('area')
        descripcion = data.get('descripcion')
        id_operador = current_user.real_id 

        if not all([order_id, tipo, area, descripcion]):
            return jsonify({"error": "Todos los campos son obligatorios"}), 400

        conn = conectar_db()
        cursor = conn.cursor()

        # 💡 Solo registramos la incidencia. El estado de la orden permanece igual.
        cursor.callproc('sp_insertar_incidencia', [order_id, tipo, id_operador, area, descripcion])
        conn.commit()

        return jsonify({"success": True})

    except Exception as e:
        if conn: conn.rollback()
        return jsonify({"error": str(e)}), 500
    finally:
        if cursor:
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()
