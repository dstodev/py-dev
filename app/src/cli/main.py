'''CLI entrypoint to the application.'''

from argparse import Namespace

from cli import cli


def main():
    args: Namespace = cli.args()

    if len(args.__dict__) > 0:
        print('Options:')
        for key, value in args.__dict__.items():
            if value:
                print(f'  {key}: {value}')


if __name__ == '__main__':
    main()
