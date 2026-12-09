#!/usr/bin/env python3
"""Subscribe to the STEB output trajectory and execute-time topic; write summary JSON on SIGINT."""
import json, math, sys, signal
import rclpy
from rclpy.node import Node
from autoware_auto_planning_msgs.msg import Trajectory
from std_msgs.msg import Float32


class Mon(Node):
    def __init__(self):
        super().__init__('steb_demo_monitor')
        self.n = 0; self.nonempty = 0; self.lens = []; self.npts = []; self.vmax = []; self.times = []
        self.create_subscription(Trajectory, '/planning/scenario_planning/trajectory', self.on_traj, 10)
        self.create_subscription(Float32, '/steb_planner_test/debug/execute_time', self.on_time, 10)

    def on_traj(self, m):
        self.n += 1
        p = m.points
        if len(p) > 1:
            self.nonempty += 1
            L = sum(math.hypot(p[i+1].pose.position.x - p[i].pose.position.x,
                               p[i+1].pose.position.y - p[i].pose.position.y) for i in range(len(p)-1))
            self.lens.append(L); self.npts.append(len(p))
            self.vmax.append(max(abs(q.longitudinal_velocity_mps) for q in p))

    def on_time(self, m):
        self.times.append(m.data)


def stats(v):
    if not v: return None
    v = sorted(v)
    return dict(mean=sum(v)/len(v), median=v[len(v)//2], max=v[-1], min=v[0])


def main():
    stop = []
    signal.signal(signal.SIGTERM, lambda *a: stop.append(1))
    signal.signal(signal.SIGINT, lambda *a: stop.append(1))
    rclpy.init()
    node = Mon()
    while not stop:  # spin_once so the Python signal handler gets a chance to run
        rclpy.spin_once(node, timeout_sec=0.2)
    s = dict(trajectories=node.n, nonempty_trajectories=node.nonempty,
             points=stats(node.npts), length_m=stats(node.lens), vmax_mps=stats(node.vmax),
             execute_time_ms=stats(node.times), execute_time_count=len(node.times))
    print(json.dumps(s, indent=1), flush=True)
    json.dump(s, open(sys.argv[1], 'w'))


if __name__ == '__main__':
    main()
