'''CLI argument parser.'''

import argparse

import project.util as util


def args():
    '''Get user-provided command-line options.'''
    pyproject = util.read_pyproject()
    name = pyproject.get('project', {}).get('name', '(no name)')
    version = pyproject.get('project', {}).get('version', '(no version)')
    description = pyproject.get('project', {}).get('description', '')

    parser = argparse.ArgumentParser(prog=name,
                                     description=f'{description}')
    parser.add_argument('--version',
                        action='version',
                        version=f'%(prog)s {version}',
                        help='show program version and exit')

    return parser.parse_args()
