"""python -B -m worker.main 100002 [--fixed] [--realtime]"""
import argparse
import json
import sys
from contextlib import redirect_stdout
from .config import WorkerError, select


def main():
    parser = argparse.ArgumentParser(description="Analyze Fresh Guard banana videos")
    parser.add_argument("numbers", type=int, nargs="+")
    parser.add_argument("--fixed", action="store_true", help="Reuse first masks for static scenes only")
    parser.add_argument("--realtime", action="store_true", help="Pace output by video time")
    args = parser.parse_args()
    try:
        for number in args.numbers:
            select(number)
        with redirect_stdout(sys.stderr):
            from .video_processor import Worker
            worker = Worker()
            for number in args.numbers:
                for data in worker.run(number, fixed=args.fixed, realtime=args.realtime):
                    print(json.dumps(data, allow_nan=False), file=sys.__stdout__, flush=True)
    except (WorkerError, ImportError) as exc:
        code = str(exc) if isinstance(exc, WorkerError) else "dependency_missing"
        print(json.dumps({"error":code}), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

