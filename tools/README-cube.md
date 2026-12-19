Cube walls (assets/cube/wall-*.jpg) are grey ink maps: white = clear glass, black = ink.
Made from Tian's photos cube-31/32/33 with:
  unwarp  cube-31.jpg w0.png 625 413 1182 413 1182 987 625 987 1000 920   (front)
  unwarp  cube-32.jpg w1.png 955 420 1245 282 1245 832 955 935 1000 920   (right)
  unwarp  cube-33.jpg w2.png 960 402 1255 287 1255 830 960 946 1000 920   (back)
  unwarp  cube-32.jpg w3.png 510 300 910 420 915 935 515 845 1000 920     (left)
  cleanwall w1.png c1.png rect:28,232,644,919 rect:682,222,982,840 seg:100,236,100,482
  cleanwall w2.png c2.png rect:60,240,664,919 rect:716,238,990,882 seg:104,244,104,570
  MINLEN=230 cleanwall w3.png c3.png
  (front wall left as is)
  alpha2jpg cN.png wall-NAME.jpg
cleanwall keeps only the wall's own panels and removes long slanted lines: the other panes' edges
and far panels that showed through the glass in the photos.
