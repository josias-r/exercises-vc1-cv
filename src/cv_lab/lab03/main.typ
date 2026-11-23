#set page(height: auto)
#set page(width: auto)
#set page(margin: 0.5cm)

= Parameters
== Detector Settings (Harris)
#box(width: 18cm)[

  - *maxCorners*: defines the limit of points being tracked aka corners being detected.
  - *qualityLevel*: according to cv docs should filter out corners with low quality -> cannot see that happening in my tests with the UI
  - *minDistance*: the min (euclidean?) distance between corners - higher means higher spacing and less clustering around textured areas
  - *blockSize*: not sure exactly, but it seems to change the corner "size" aka push the corner deeper into the detected corner area, almost like padding
  - *gaussian_ksize*: the gaussian filter applied before detection i assume to avoid noise false positives
]

== KLT-Tracking (Lucas-Kanade)
#box(width: 18cm)[
  - *Window Size*: seems to effect how good motion is tracked. higher window size seems to be more robust to fast motion.
  - *Pyramid Levels*: not sure, cant see a difference
  - *Max Iterations*: i assume this limits and algorithm that should converge. i cannot see a difference when changing this value
  - *Epsilon*: i assume this is the threshold for convergence. i cannot see a difference when changing this value
]

= Failure Scenarios
== Scenario 1: Fast Motion
#box(width: 18cm)[
  The tracking fails when the motion is too fast. The KLT tracker assumes that the motion between frames is small, so if the object moves too much between frames, the tracker may lose track of it.
]
== Scenario 2: Occlusion
#box(width: 18cm)[
  The tracking fails when the object is occluded by another object. The KLT tracker relies on the appearance of the object to track it, so if the object is occluded, the tracker may lose track of it.
]

= Stabilization
```py
    def stabilize(self, prev_pts, curr_pts):
        T = None
        if prev_pts is not None and curr_pts is not None and len(prev_pts) >= 2:
            T, _ = cv2.estimateAffinePartial2D(prev_pts, curr_pts)

        if T is not None:
            dx = T[0, 2]
            dy = T[1, 2]
            da = np.arctan2(T[1, 0], T[0, 0])
        else:
            # fallback if estimation fails
            dx, dy, da = 0.0, 0.0, 0.0

        self.cumulative_x += dx
        self.cumulative_y += dy
        self.cumulative_a += da
        self.trajectory.append(
            (self.cumulative_x, self.cumulative_y, self.cumulative_a)
        )

        window_size = max(1, int(self.smoothing_radius))
        window = self.trajectory[-window_size:]
        smooth_x, smooth_y, smooth_a = np.mean(window, axis=0)
        self.smooth_trajectory.append((smooth_x, smooth_y, smooth_a))

        diff_x = smooth_x - self.cumulative_x
        diff_y = smooth_y - self.cumulative_y
        diff_a = smooth_a - self.cumulative_a

        dx_smooth = dx + diff_x
        dy_smooth = dy + diff_y
        da_smooth = da + diff_a

        m = np.array(
            [
                [np.cos(da_smooth), -np.sin(da_smooth), dx_smooth],
                [np.sin(da_smooth), np.cos(da_smooth), dy_smooth],
            ],
            dtype=np.float32,
        )

        raw_delta = (dx, dy)
        smooth_delta = (dx_smooth, dy_smooth)
        return m, raw_delta, smooth_delta
```

== Works well
- High freq/small amplitude shake is effectively removed by moving average window
- scenes with static objects and backgorund
- 2D Motions which can be approximated by a translation and rotation (no scaling or perspective changes)

== Fails or degrades
- Large amplitude shakes are not effectively removed by moving average window
- Scenes with only a few stationary objects and a lot of moving objects (e.g. people walking)
- Video files with line-by-line changes -> shakes inside a frame are not effectively removed
