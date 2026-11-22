from flask import Blueprint, render_template, url_for

vendedores_bp = Blueprint('vendedores', __name__, url_prefix='/vendedores')

@vendedores_bp.route('/')
def index():
    return render_template('vendedores/vendedores.html')

@vendedores_bp.route('/incidencia.html')
def incidencia_page():
    return render_template(
        'vendedores/incidencia.html',
        url_vendedores=url_for('vendedores.index')
    )

@vendedores_bp.route('/guia.html')
def guia_page():
   return render_template(
           'vendedores/guia.html',
           url_vendedores=url_for('vendedores.index')
       )