'''Miscellaneous utility functions.'''

import datetime
import tomllib
from pathlib import Path


def timestamp() -> str:
    '''Get the current timestamp in UTC.

    :return: The current timestamp in UTC.
    :rtype: str
    '''
    return datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%d_%H-%M-%SZ')


def read_toml(path: Path) -> dict:
    '''Read a TOML file and return its contents as a dictionary.

    :param path: The path to the TOML file.
    :type path: Path
    :return: The contents of the TOML file as a dictionary.
    :rtype: dict
    '''
    with open(path, 'rb') as f:
        return tomllib.load(f)


def read_pyproject() -> dict:
    '''Read the pyproject.toml file and return its contents as a dictionary.

    :return: The contents of the pyproject.toml file as a dictionary.
    :rtype: dict
    '''
    this_file = Path(__file__)
    app_dir = this_file.parent
    src_dir = app_dir.parent
    root_dir = src_dir.parent
    pyproject_path = root_dir / 'pyproject.toml'
    return read_toml(pyproject_path)
