from setuptools import setup
from Cython.Build import cythonize

setup(
    name="TuiCythonApp",
    # Apenas o nome do arquivo basta, o setuptools acha ele se estiver na mesma pasta
    ext_modules=cythonize("tui_cython.pyx", compiler_directives={'language_level': "3"}),
    zip_safe=False,
)