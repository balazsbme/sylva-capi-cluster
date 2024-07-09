#!/usr/bin/python3
"""
    The aim of this python script is to gather CPU topology information for current
    system in order to compute the GRUB command line parameters required to isolate
    some cpus for kubernetes workload and allocated others to kernel, systemd and irq

    it takes several arguments:
    --total-housekeeping-cpus  <int> [required]: the number of CPU to dedicate to kernel, systemd and irq
    --output-file        <file-path> [required]: Yaml file create with CPU information and GRUB command line

    This script saves result into a file which will be read by others processes later
"""
import subprocess
from itertools import groupby
from operator import itemgetter
import yaml
import argparse
import logging
import sys
from pathlib import Path

filename = __file__.split('/')[-1]

logging.basicConfig(
    level=logging.INFO,
    format='%(levelname)s:'+filename+':%(message)s',
    stream=sys.stdout)


def group_helper(unsorted_cores):
    ranges = []
    items = sorted([int(x) for x in unsorted_cores.split(',')])
    for _, group in groupby(enumerate(items), lambda index_item: index_item[0] - index_item[1]):
        group = list(map(itemgetter(1), group))
        if len(group) > 1:
            ranges.append(f"{group[0]}-{group[-1]}")
        else:
            ranges.append(f"%{group[0]}")
    return ','.join(ranges)


def compute_related_siblings(start, core_num, numa, siblings, calc_type):
    """
        return a string:
        - either a cpu list string like "0,32,1,33,2,34"
        - cpu mask like 0x040000
    """
    if core_num == 1:
        cores = str(start)
    elif core_num == 'all':
        cores = 'all'
    elif core_num == 'fill':
        cores = '{}-'.format(start)
    else:
        cores = '{}-{}'.format(start, start+int(core_num)-1)
    intersect = " --intersect PU"
    if calc_type == 'mask':
        intersect = " --taskset"
    pus = 'all' if bool(siblings) else 0
    cmd = ['sh', '-c', '/usr/bin/hwloc-calc --physical-output{} numa:{}.core:{}.pu:{}'.format(intersect, numa, cores, pus)]
    output = subprocess.check_output(cmd)
    return output.strip().decode('utf-8')


def get_topology(kind, numa=None, core=None):
    """
        return a list of kind (numa, core, cpu) depending of args
    """
    cmds = dict(
        numas="NUMA numa:all",
        cores=f"CORE numa:{numa}",
        cpus=f"PU numa:{numa}.core:{core}"
    )
    cmd = ['sh', '-c', f'/usr/bin/hwloc-calc --physical-output --intersect {cmds[kind]}']
    output = subprocess.check_output(cmd)
    return [int(x) for x in output.strip().decode('utf-8').split(',')]


def get_cpu_model():
    """
        return cpu model name
    """
    cmd = ['sh', '-c', 'cat /proc/cpuinfo | grep -m 1 "model name" | cut -d":" -f 2 ']
    output = subprocess.check_output(cmd)
    return output.strip().decode('utf-8')


def dump_result_in_file(result, file, status="ok"):
    with open(file, "w") as f:
        result['status'] = status
        f.write(
            yaml.safe_dump(result)
        )


def log_error_and_stop(message, file, result={}):
    logging.error(message)
    result['status'] = f"error: {message}"
    dump_result_in_file(result, file)
    raise Exception(msg=msg)


result = {}
if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Compute cpu pinning for Sylva baremetal host')
    parser.add_argument('--total-housekeeping-cpus',
                        dest='total_housekeeping_cpus',
                        type=int,
                        required=True,
                        help='number of cpus to dedicate for kernel, systemd and irq affinity')
    parser.add_argument('--output-file',
                        dest='output_file',
                        type=str,
                        required=True,
                        help='file where result is saved as yaml')
    args = parser.parse_args()
    path = Path(args.output_file)
    if path.exists() and path.is_file():
        logging.warning(f"{path} will be overwritten")
    if path.exists() and path.is_dir():
        msg = f"{path} must not be a directory"
        logging.error(msg)
        raise Exception(msg)
    try:
        output = subprocess.check_output(['hwloc-calc', '--version'])
    except OSError:
        msg = "hwloc package is probably not installed on this machine"
        log_error_and_stop(msg, args.output_file)
    if not args.total_housekeeping_cpus >= 2:
        msg = "Total housekeeping CPU must be >= 2"
        log_error_and_stop(msg, args.output_file)
    start = 0
    nb_numas = len(get_topology('numas'))
    nb_cores = len(get_topology('cores', numa=0))
    thread_per_core = len(get_topology('cpus', numa=0, core=0))
    cpu_model = get_cpu_model()
    topology = dict(
        cpu_model=cpu_model, nb_numa=nb_numas, nb_cores=nb_cores,
        threads_per_core=thread_per_core, total_threads=(nb_numas*nb_cores*thread_per_core))
    result = dict(topology=topology)
    logging.info(f"CPU topology: {topology}")
    all_cpus = compute_related_siblings(0, 'all', 'all', True, 'cpu')
    logging.info(f"All vcpus : {all_cpus}")
    if len(all_cpus.split(',')) >= args.total_housekeeping_cpus:
        kernel_cpus = compute_related_siblings(
            start, core_num=(args.total_housekeeping_cpus/thread_per_core), numa='all', siblings=True, calc_type='cpu')
        result['kernel_cpus'] = kernel_cpus
        logging.info(f"Kernel cpus : {kernel_cpus}")
        remaining_intensive_cores = set(all_cpus.split(",")) - set(kernel_cpus.split(","))
        if remaining_intensive_cores:
            isolated_cpus = group_helper(','.join(remaining_intensive_cores))
            result['isolated_cpus'] = isolated_cpus
            logging.info(f"Isolated cpus : {isolated_cpus}")
            grub_cmd_line = f"nohz=on nohz_full={isolated_cpus} "
            grub_cmd_line += f"systemd.cpu_affinity={kernel_cpus} irqaffinity={kernel_cpus}"
            logging.info(f"GRUB extra args : {grub_cmd_line}")
            result['cmdline'] = grub_cmd_line
            dump_result_in_file(result, args.output_file)
        else:
            msg = "All CPU are reserved for kernel, no more CPU available for workload !"
            log_error_and_stop(msg, args.output_file, result)
    else:
        msg = (f"Not enough CPU on this baremetal host {len(all_cpus.split(','))} "
               f"required: {args.total_housekeeping_cpus}")
        log_error_and_stop(msg, args.output_file, result)
