import Foundation

/// Contenido ficticio para la primera ejecución del piloto.
enum DemoData {
  static let samples: [Material] = [
    Material(
      title: "Cables jumper de colores", category: "Electrónica",
      description:
        "Lote de 5 cables macho–hembra para protoboard. Funcionamiento por comprobar. Se entrega el lote completo.",
      measurements: "Aprox. 20 cm cada uno", zone: "Cono Norte · Arequipa", distance: 1.2,
      owner: "Valeria · datos demo", icon: "cable.connector"),
    Material(
      title: "Retazos de madera MDF", category: "Maquetas",
      description:
        "Tres piezas sobrantes de una maqueta. Tienen algunas marcas de lápiz y se pueden volver a cortar.",
      measurements: "Aprox. 30 × 40 cm · 3 mm", zone: "Cerro Colorado", distance: 2.4,
      owner: "Diego · datos demo", icon: "square.stack.3d.up.fill"),
    Material(
      title: "Papeles para nuevas ideas", category: "Arte",
      description:
        "Pliegos de cartulina y papeles de colores. Algunos están recortados. Ideales para bocetos o collage.",
      measurements: "Tamaños variados", zone: "Yanahuara", distance: 4.1,
      owner: "Lucía · datos demo", icon: "paintpalette.fill"),
    Material(
      title: "Protoboard pequeña", category: "Electrónica",
      description: "Protoboard usada en prácticas. Sin cables ni fuente. No probada recientemente.",
      measurements: "Sin indicar", zone: "Cercado", distance: 7.3, owner: "Marco · datos demo",
      icon: "cpu.fill"),
    Material(
      title: "Cartón para maquetas", category: "Maquetas",
      description: "Dos piezas limpias de cartón corrugado, listas para un nuevo proyecto.",
      measurements: "Aprox. 50 × 70 cm", zone: "Cono Norte · Arequipa", distance: 0.8,
      owner: "Ana · datos demo", icon: "shippingbox.fill"),
  ]
}
