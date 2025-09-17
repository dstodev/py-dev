'''Tests for project.util'''
from project.util import read_pyproject, read_toml, timestamp


def test_timestamp(uncap):
    stamp = timestamp()
    uncap(stamp)


def test_read_toml(uncap, tmp_file):
    toml_file = tmp_file('example.toml',
                         '[section]',
                         'key = "value"')
    uncap(toml_file)

    data = read_toml(toml_file)
    assert data == {'section': {'key': 'value'}}


def test_read_pyproject():
    data = read_pyproject()
    assert 'project' in data
