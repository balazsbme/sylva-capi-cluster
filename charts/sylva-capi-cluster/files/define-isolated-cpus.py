#!/usr/bin/python3
"""
    The aim of this python script is to gather CPU topology information for current
    system in order to compute the GRUB command line parameters required to isolate
    some cpus for kubernetes workload and allocate others to kernel, systemd and irq

    it takes several arguments:
    --reserved-system-cores  <int> [required]: the number of cores to dedicate to kernel,
                                             systemd and irq
    --output-file        <file-path> [required]: Yaml file create with CPU information
                                                 and GRUB command line

    This script saves result into a file which will be later read by others processes
"""
import subprocess
from itertools import groupby
from operator import itemgetter
import yaml
import json
import argparse
import logging
import sys
from pathlib import Path
import os

filename = __file__.split('/')[-1]

logging.basicConfig(
    level=logging.INFO,
    format='%(levelname)s:' + filename + ':%(message)s',
    stream=sys.stdout)


class CpuTool:
    def __init__(self):
        self.discover_cpu_topology()

    def discover_cpu_topology(self):
        """
            discover cpu topology: cpu, core, numa, cpu model
            populates:
            self.topology : json result of `lscpu -e -J` command
            self.cores : dict of cores with theirs associated cpus and numa
                example:
                    {
                        '0': { 'cpus': ['0','64'], 'numa': 0 },
                        '1': { 'cpus': ['1','65'], 'numa': 0 },
                        ....
                        '32': { 'cpus': ['32','96'], 'numa': 1 },
                        ....
                    }
        """
        cmd = ['sh', '-c', 'LC_ALL=C lscpu -e=CPU,CORE,SOCKET,NODE -J']
        output = subprocess.check_output(cmd)
        self.topology = json.loads(output.strip().decode('utf-8')).get('cpus')
        self.nb_numas = len(set([k['node'] for k in self.topology]))
        self.nb_cores = len(set([k['core'] for k in self.topology if k['node'] == '0']))
        self.nb_threads_per_core = len(
            set([k['cpu'] for k in self.topology if k['node'] == '0' and k['core'] == '0']))
        self.cores = {}
        for item in self.topology:
            if self.cores.get(item['core']):
                self.cores[item['core']]['cpus'].append(item['cpu'])
            else:
                self.cores[item['core']] = dict(cpus=[item['cpu']], numa=item['node'])
        cmd = ['sh', '-c', 'cat /proc/cpuinfo | grep -m 1 "model name" | cut -d":" -f 2 ']
        output = subprocess.check_output(cmd)
        self.cpu_model = output.strip().decode('utf-8')

    def get_allcpus_as_string(self):
        return ','.join([str(k['cpu']) for k in self.topology])

    def compute_related_siblings(self, core_num):
        """
            return cpus list corresponding to core_num from 1st core #0
            if multiple numas, cpus are spread over numas
        """
        cpus = []
        for numa_id in range(0, self.nb_numas):
            current_numa_cores = []
            for core in self.cores:
                if str(self.cores[core]['numa']) == str(numa_id):
                    current_numa_cores.append(self.cores[core])
            for i in range(0, int(core_num / self.nb_numas)):
                cpus += current_numa_cores[i]['cpus']
        return ",".join([str(cpu) for cpu in cpus])

    def group_helper(self, unsorted_cores):
        ranges = []
        items = sorted([int(x) for x in unsorted_cores.split(',')])
        for _, group in groupby(enumerate(items), lambda index_item: index_item[0] - index_item[1]):
            group = list(map(itemgetter(1), group))
            if len(group) > 1:
                ranges.append(f"{group[0]}-{group[-1]}")
            else:
                ranges.append(f"%{group[0]}")
        return ','.join(ranges)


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
    raise Exception(message)


result = {}
# pylama:ignore=C901
if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Compute cpu pinning for Sylva baremetal host')
    parser.add_argument('--reserved-system-cores',
                        dest='reserved_system_cores',
                        type=int,
                        required=True,
                        help="""
                            number of cores to dedicate for kernel, systemd and irq affinity
                            must be >= 1
                            """)
    parser.add_argument('--output-file',
                        dest='output_file',
                        type=str,
                        required=True,
                        help='file where result is saved as yaml')
    args = parser.parse_args()

    path = Path(args.output_file)
    if path.parent.exists():
        if path.exists() and path.is_file():
            logging.warning(f"{path} will be overwritten")
        if path.exists() and path.is_dir():
            msg = f"{path} must not be a directory"
            logging.error(msg)
            raise Exception(msg)
    else:
        try:
            os.makedirs(str(path.parent))
        except PermissionError:
            msg = f"Permission error to create {path.parent}"
            logging.error(msg)
            raise Exception(msg)

    try:
        output = subprocess.check_output(['lscpu', '--version'])
    except OSError:
        msg = "lscpu package is probably not installed on this machine (package util-linux)"
        log_error_and_stop(msg, args.output_file)

    tool = CpuTool()

    if args.reserved_system_cores < 1:
        msg = f"--reserved-system-cores {args.reserved_system_cores}"
        msg += " but must be >= 1"
        log_error_and_stop(msg, args.output_file)

    topology = dict(
        cpu_model=tool.cpu_model, nb_numa=tool.nb_numas, nb_cores=tool.nb_cores,
        threads_per_core=tool.nb_threads_per_core,
        total_threads=(tool.nb_numas * tool.nb_cores * tool.nb_threads_per_core))

    result = dict(topology=topology)

    logging.info(f"CPU topology: {topology}")

    all_cpus = tool.get_allcpus_as_string()

    logging.info(f"All vCPUs : {all_cpus}")
    if len(all_cpus.split(',')) >= (args.reserved_system_cores * tool.nb_threads_per_core):
        kernel_cpus = tool.compute_related_siblings(
            core_num=args.reserved_system_cores
        )
        result['kernel_cpus'] = kernel_cpus
        logging.info(f"Kernel cpus : {kernel_cpus}")
        remaining_intensive_cpus = set(all_cpus.split(",")) - set(kernel_cpus.split(","))
        if remaining_intensive_cpus:
            workload_cpus = tool.group_helper(','.join(remaining_intensive_cpus))
            result['workload_cpus'] = workload_cpus
            logging.info(f"Workload CPUs : {workload_cpus}")
            grub_cmd_line = f"nohz=on nohz_full={workload_cpus} "
            grouped_kernel_cpus = tool.group_helper(kernel_cpus)
            grub_cmd_line += f"systemd.cpu_affinity={grouped_kernel_cpus} "
            grub_cmd_line += f"irqaffinity={grouped_kernel_cpus}"
            logging.info(f"GRUB extra args : {grub_cmd_line}")
            result['cmdline'] = grub_cmd_line
            dump_result_in_file(result, args.output_file)
        else:
            msg = "All CPU are reserved for kernel, no more CPU available for workload !"
            log_error_and_stop(msg, args.output_file, result)
    else:
        msg = (f"Not enough CPUs on this baremetal host {len(all_cpus.split(','))} "
               f"required: {args.reserved_system_cores}")
        log_error_and_stop(msg, args.output_file, result)
