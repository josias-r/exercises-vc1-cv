#set page(height: auto)
#set page(width: auto)
#set page(margin: 0.5cm)

= Face detection


#box(width: 40em)[
  I created a large comparison (AI did the code) to compare face recognition and face detection models against reference pictures of me and random other pictures of people/animals.

  A few things I found interesting:
  - The smaller model `yunet` did not recognize faces in the monkey pictures.
  - No faces were detected for the cute small fox picture in any case.
  - The reference image of me wearing a cap was the worst case to match against my other pictures, and also it was seldom matched with the other pictures as reference.
  - Facial hair/long hair and age seem to have much less on an impact of how good the models match me.
  - Interestingely the two female cartoon characters were both matched as high confidence _male_ detections. The models seem to have trouble with stylized faces.
  - The models consistently matched humans better then animals - except for one of my REF images a monkey and cartoon is closer matched then benedict cumberbatch to me.
  - The "face-alike" images of objects and things were never detected as faces, so it is "better" then humans in that regards.
]

== RetinaFace + ArcFace
#image(width: 40em, "results_retinaface_arcface.png")
== RetinaFace + VGGFace
#image(width: 40em, "results_retinaface_vgg-face.png")
== Yunet + ArcFace
#image(width: 40em, "results_yunet_arcface.png")
== Yunet + VGGFace
#image(width: 40em, "results_yunet_vgg-face.png")
