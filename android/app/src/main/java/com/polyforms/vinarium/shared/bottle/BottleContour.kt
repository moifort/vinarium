package com.polyforms.vinarium.shared.bottle

import android.graphics.Path
import android.graphics.PointF

/**
 * The outlines of real bottles (`BottleContour.swift`), traced from glassmakers' sheets and
 * photographs: half the glass's width in millimetres at each height below the mouth, joined by a
 * curve that never overshoots a measured point.
 */
enum class BottleContour(
    /** Its sheet of glass (`glass-<id>`). */
    val id: String,
    /** Where the neck starts to widen and where the body reaches its width, in millimetres. */
    val shoulderStart: Float,
    val shoulderEnd: Float,
    /** Half the width of the neck, in millimetres. */
    throat: Float,
    /** Where the mouth sits in the 300-unit drawing: a beer or a flask stands lower beside a wine. */
    val mouth: Float,
    foil: Float,
    /** Height below the mouth and half width, in turn. */
    measured: FloatArray,
) {
    BORDEAUX(
        "bordeaux", 62f, 103f, throat = 14.8f, mouth = 8f, foil = 54f,
        floatArrayOf(
            0f, 13.75f, 0.5f, 14.55f, 2.5f, 14.55f, 4f, 14.95f, 13.5f, 14.93f, 15.5f, 13.69f, 18.5f, 13.69f,
            60f, 15.35f, 63.5f, 15.62f, 66.5f, 16.09f, 70f, 17.26f, 73.5f, 19.43f, 75.5f, 21.11f, 81f, 26.65f,
            84f, 29.38f, 86f, 30.94f, 89.5f, 33.05f, 93f, 34.72f, 97f, 36.09f, 101.5f, 37.06f, 106f, 37.53f,
            120f, 37.8f, 294f, 37.66f, 296.05f, 37.3f, 297.86f, 36.26f, 298.91f, 35.1f, 299.64f, 33.71f, 300f, 31.66f,
        ),
    ),
    BURGUNDY(
        "burgundy", 60f, 154f, throat = 15.35f, mouth = 8f, foil = 52f,
        floatArrayOf(
            0f, 14.72f, 0.5f, 15.52f, 5.5f, 15.52f, 6f, 14.64f, 6.5f, 14.6f, 7f, 15.38f, 8f, 15.92f,
            16.5f, 15.92f, 18f, 14.73f, 27f, 14.92f, 28f, 15.1f, 51.5f, 15.53f, 60.5f, 16.15f, 71f, 17.52f,
            82.5f, 19.75f, 92.5f, 22.46f, 102.5f, 25.79f, 120f, 32.47f, 132.5f, 36.23f, 139f, 37.76f, 146.5f, 39.15f,
            154f, 40.15f, 161.5f, 40.8f, 174f, 41.2f, 224f, 41.02f, 289.1f, 41.11f, 291.49f, 40.69f, 293.6f, 39.47f,
            294.83f, 38.13f, 295.68f, 36.51f, 296.1f, 34.11f,
        ),
    ),
    FLUTE(
        "flute", 80f, 205f, throat = 14.7f, mouth = 8f, foil = 52f,
        floatArrayOf(
            0f, 13.34f, 0.5f, 14.14f, 6.5f, 14.14f, 7f, 13.59f, 8f, 14.22f, 9f, 14.48f, 15f, 14.73f,
            16f, 14.54f, 17.5f, 13.55f, 20.5f, 13.45f, 24.5f, 13.85f, 32f, 14.24f, 60.5f, 15.06f, 70.5f, 15.7f,
            80.5f, 16.8f, 93f, 18.66f, 104.5f, 20.78f, 151.5f, 31.35f, 165.5f, 34.14f, 173f, 35.39f, 181f, 36.46f,
            190.5f, 37.42f, 197.5f, 37.89f, 207.5f, 38.29f, 223.5f, 38.45f, 265.5f, 38.45f, 288.5f, 38.15f, 322f, 38.05f,
            324.39f, 37.63f, 326.5f, 36.41f, 327.73f, 35.07f, 328.58f, 33.45f, 329f, 31.05f,
        ),
    ),
    CHAMPAGNE(
        "champagne", 72f, 187f, throat = 15.05f, mouth = 8f, foil = 104f,
        floatArrayOf(
            0f, 13.2f, 0.8f, 14.6f, 4f, 15.2f, 9f, 15.3f, 14f, 14.6f, 18f, 14.3f, 24f, 14.9f,
            29f, 16.4f, 32f, 16.6f, 35f, 15.4f, 37.5f, 14.86f, 50.5f, 15.14f, 64f, 16.02f, 72.5f, 16.8f,
            82f, 18f, 89.5f, 19.17f, 106f, 22.44f, 118.5f, 25.68f, 128.5f, 28.79f, 150f, 36.47f, 161.5f, 39.73f,
            168f, 41.27f, 173f, 42.24f, 180f, 43.25f, 187f, 43.93f, 198f, 44.4f, 218f, 44.25f, 294f, 44.48f,
            299f, 44.33f, 302.5f, 43.83f, 309f, 43.83f, 311.39f, 43.41f, 313.5f, 42.19f, 314.73f, 40.85f, 315.58f, 39.23f,
            316f, 36.83f,
        ),
    ),
    PROVENCE(
        "provence", 77f, 170f, throat = 12.95f, mouth = 8f, foil = 54f,
        floatArrayOf(
            0f, 12.06f, 0.5f, 12.86f, 3f, 12.86f, 4.5f, 13.26f, 15.5f, 13.23f, 17.5f, 12.23f, 23.5f, 12.23f,
            25f, 12.48f, 34.5f, 12.48f, 37f, 12.74f, 70.5f, 13.42f, 77f, 13.82f, 83f, 14.5f, 90.5f, 15.79f,
            98f, 17.59f, 143.5f, 30.56f, 152.5f, 32.95f, 162f, 34.87f, 166.5f, 35.44f, 171f, 35.77f, 177f, 35.84f,
            188.5f, 35.54f, 212.5f, 34.63f, 249.5f, 32.9f, 256f, 32.76f, 265f, 33.27f, 283f, 35.54f, 289.5f, 36.2f,
            296.5f, 36.5f, 303.5f, 36.33f, 323f, 34.53f, 325.39f, 34.11f, 327.5f, 32.9f, 328.73f, 31.55f, 329.58f, 29.93f,
            330f, 27.53f,
        ),
    ),
    CLAVELIN(
        "clavelin", 66f, 118f, throat = 13.4f, mouth = 8f, foil = 72f,
        floatArrayOf(
            0f, 9.8f, 0.5f, 10.6f, 2.5f, 10.6f, 3.5f, 11.93f, 5f, 12.86f, 6f, 12.35f, 6.5f, 12.36f,
            7f, 10.8f, 7.5f, 11.05f, 8f, 11.39f, 10f, 14.17f, 11.5f, 15.85f, 13f, 16.5f, 13.5f, 16.98f,
            14.5f, 16.82f, 15.5f, 16.38f, 16.5f, 15.68f, 18f, 14.13f, 20f, 13.72f, 20.5f, 12.94f, 24.5f, 12.66f,
            26f, 13.01f, 26.5f, 12.78f, 27f, 13.03f, 28.5f, 12.9f, 29f, 13.12f, 48.5f, 13.83f, 56.5f, 14.4f,
            66f, 15.83f, 72f, 17.03f, 76.5f, 18.18f, 80.5f, 19.52f, 84f, 20.97f, 89f, 23.56f, 92f, 25.46f,
            94.5f, 27.48f, 97.5f, 30.31f, 105f, 38.48f, 109f, 41.68f, 111f, 42.76f, 113f, 43.51f, 115f, 44.05f,
            118f, 44.54f, 125f, 45f, 240f, 45f, 242.39f, 44.58f, 244.5f, 43.36f, 245.73f, 42.02f, 246.58f, 40.39f,
            247f, 38f,
        ),
    ),
    PORT(
        "port", 84f, 122f, throat = 16.1f, mouth = 8f, foil = 38f,
        floatArrayOf(
            0f, 13.66f, 0.5f, 14.46f, 6f, 14.49f, 15.5f, 15.5f, 17.5f, 15.46f, 19f, 13.98f, 20f, 13.76f,
            24.5f, 15.55f, 25f, 15.35f, 26.5f, 13.76f, 27f, 13.67f, 53f, 17.02f, 63f, 18.09f, 71f, 18.48f,
            84.5f, 18.32f, 87.5f, 18.61f, 90f, 19.48f, 92.5f, 21.17f, 95f, 23.54f, 101.5f, 30.64f, 104.5f, 33.16f,
            107.5f, 35.16f, 111.5f, 37.2f, 116.5f, 39.02f, 121f, 40.03f, 125.5f, 40.49f, 131.5f, 40.51f, 250.5f, 37.44f,
            286.5f, 36.66f, 299.5f, 36.56f, 301.89f, 36.14f, 304f, 34.92f, 305.23f, 33.58f, 306.08f, 31.95f, 306.5f, 29.56f,
        ),
    ),
    LONGNECK(
        "longneck", 80f, 117f, throat = 14.1f, mouth = 12f, foil = 40f,
        floatArrayOf(
            0f, 12.26f, 1f, 12.96f, 2f, 13.34f, 2.5f, 13.26f, 4f, 12.16f, 6f, 12.16f, 7f, 12.75f,
            7.5f, 12.77f, 8.5f, 13.27f, 10f, 13.73f, 11f, 13.74f, 12f, 14.12f, 15.5f, 14.12f, 17.5f, 12.82f,
            18f, 12.57f, 18.5f, 12.58f, 20f, 12.94f, 23.5f, 12.94f, 25.5f, 13.53f, 27f, 13.7f, 33f, 13.96f,
            46.5f, 15.41f, 51f, 15.69f, 56.5f, 16.4f, 64f, 16.48f, 79.5f, 17.61f, 83.5f, 18.53f, 87f, 19.89f,
            92f, 22.55f, 97.5f, 25.78f, 103f, 28.1f, 106.5f, 29.14f, 110f, 29.86f, 117f, 30.45f, 121.5f, 30.59f,
            136.5f, 30.2f, 203.5f, 30.2f, 209.5f, 30.4f, 221.5f, 30.2f, 223.21f, 29.9f, 224.71f, 29.03f, 225.6f, 28.07f,
            226.2f, 26.91f, 226.5f, 25.2f,
        ),
    ),
    ALE(
        "ale", 86f, 118f, throat = 14.4f, mouth = 34f, foil = 40f,
        floatArrayOf(
            0f, 12.42f, 0.5f, 12.42f, 1.5f, 13.18f, 2.5f, 13.42f, 3.5f, 13.42f, 4.5f, 13.14f, 5f, 12.63f,
            5.5f, 12.43f, 7.5f, 12.43f, 8.5f, 13.03f, 10f, 13.22f, 11f, 13.82f, 14f, 14.41f, 17f, 14.17f,
            18.5f, 12.71f, 19.5f, 12.63f, 22f, 13.17f, 23.5f, 13.22f, 24.5f, 13.45f, 25f, 13.82f, 27f, 13.89f,
            37.5f, 15.92f, 47f, 17.42f, 55.5f, 18.47f, 68.5f, 18.75f, 80f, 17.97f, 84f, 18.14f, 86f, 18.8f,
            87.5f, 19.78f, 89f, 21.09f, 96f, 28.42f, 99f, 30.98f, 102f, 33.06f, 105f, 34.63f, 108.5f, 35.96f,
            112f, 36.78f, 116.5f, 37.54f, 120.5f, 37.7f, 132.5f, 37.5f, 216f, 37.5f, 221.5f, 37.69f, 233f, 37.65f,
            235.05f, 37.29f, 236.86f, 36.25f, 237.91f, 35.09f, 238.64f, 33.71f, 239f, 31.65f,
        ),
    ),
    STEINIE(
        "steinie", 29f, 87f, throat = 13.8f, mouth = 70f, foil = 30f,
        floatArrayOf(
            0f, 11.99f, 0.5f, 12.51f, 2f, 13.05f, 3.5f, 12.85f, 5f, 12.06f, 6f, 12.1f, 7.5f, 12.84f,
            10f, 13.31f, 11f, 13.84f, 15.5f, 13.84f, 16.5f, 13.45f, 17.5f, 12.61f, 19f, 12.26f, 27f, 12.51f,
            28f, 13.01f, 29f, 13.14f, 33.5f, 14.59f, 42.5f, 18.87f, 47f, 20.65f, 50f, 21.49f, 58.5f, 22.85f,
            62.5f, 23.86f, 66f, 25.52f, 74f, 30.83f, 76.5f, 32.2f, 80f, 33.58f, 82.5f, 34.31f, 87f, 35.11f,
            137.5f, 35.2f, 156f, 34.8f, 169f, 34.98f, 170.71f, 34.68f, 172.21f, 33.81f, 173.1f, 32.85f, 173.7f, 31.69f,
            174f, 29.98f,
        ),
    ),
    LARGE_BEER(
        "largeBeer", 87f, 131f, throat = 15.5f, mouth = 26f, foil = 60f,
        floatArrayOf(
            0f, 14.04f, 1.5f, 14.13f, 3f, 15.55f, 4f, 15.55f, 5f, 15.94f, 6.5f, 15.94f, 7.5f, 15.55f,
            8f, 15.55f, 10f, 14.09f, 10.5f, 13.97f, 11f, 13.97f, 11.5f, 14.76f, 12f, 14.76f, 13.5f, 15.55f,
            15f, 15.55f, 15.5f, 15.39f, 16.5f, 13.99f, 17.5f, 13.58f, 20.5f, 13.97f, 26.5f, 13.77f, 27.5f, 13.97f,
            41f, 14.65f, 48f, 14.81f, 56f, 16.01f, 67f, 18.8f, 71f, 19.53f, 78f, 20.16f, 85f, 20.32f,
            87f, 20.6f, 89.5f, 21.41f, 92.5f, 23.15f, 103f, 32.07f, 106f, 34.16f, 110f, 36.44f, 112.5f, 37.54f,
            116f, 38.57f, 119.5f, 39.21f, 122.5f, 39.45f, 131f, 39.75f, 144.5f, 39.75f, 150.5f, 39.95f, 231f, 39.95f,
            257f, 39.55f, 283f, 39.42f, 285.39f, 38.99f, 287.5f, 37.78f, 288.73f, 36.43f, 289.58f, 34.81f, 290f, 32.42f,
        ),
    ),
    WHISKY(
        "whisky", 75f, 120f, throat = 15.2f, mouth = 20f, foil = 49f,
        floatArrayOf(
            0f, 13.99f, 1f, 13.99f, 2f, 14.91f, 4.5f, 15.24f, 13.5f, 15.24f, 14f, 15.04f, 15f, 14.18f,
            17f, 14.02f, 27.5f, 15.07f, 41f, 16.95f, 49.5f, 17.82f, 53f, 17.91f, 58f, 17.75f, 71.5f, 16.51f,
            75f, 16.73f, 77.5f, 17.66f, 79.5f, 19.04f, 82f, 21.59f, 87f, 27.84f, 89.5f, 30.59f, 93f, 33.64f,
            97f, 36.43f, 101.5f, 38.91f, 106.5f, 40.88f, 111f, 42.01f, 116f, 42.66f, 123.5f, 42.69f, 215.5f, 39.1f,
            263.73f, 37.73f, 265.78f, 37.37f, 267.58f, 36.33f, 268.64f, 35.17f, 269.36f, 33.79f, 269.73f, 31.73f,
        ),
    ),
    COGNAC(
        "cognac", 62f, 120f, throat = 14.8f, mouth = 10f, foil = 51f,
        floatArrayOf(
            0f, 13.21f, 1.5f, 13.21f, 2.5f, 14.21f, 3.5f, 14.57f, 4.5f, 14.66f, 11f, 14.84f, 11.5f, 14.81f,
            12f, 14.37f, 14f, 14.84f, 14.5f, 14.63f, 15.5f, 13.64f, 19.5f, 13.59f, 52.5f, 15.57f, 57f, 16.05f,
            61.5f, 16.82f, 68f, 18.44f, 73.5f, 20.26f, 100f, 31.58f, 106.5f, 34.16f, 113f, 36.04f, 116f, 36.55f,
            120f, 36.9f, 149f, 37.19f, 226.5f, 37.1f, 232.5f, 36.92f, 252.5f, 36.92f, 276.5f, 36.65f, 292.77f, 36.32f,
            294.82f, 35.96f, 296.62f, 34.91f, 297.68f, 33.76f, 298.4f, 32.37f, 298.77f, 30.32f,
        ),
    ),
    BASQUAISE(
        "basquaise", 71f, 159f, throat = 11.5f, mouth = 44f, foil = 69f,
        floatArrayOf(
            0f, 9.75f, 1.5f, 9.75f, 2f, 10.34f, 3f, 11.03f, 11f, 11.03f, 11.5f, 11.07f, 12f, 11.37f,
            13.5f, 11.55f, 18f, 11.55f, 18.5f, 11.37f, 20.5f, 11.55f, 22.5f, 10.68f, 23.5f, 10.85f, 24f, 10.68f,
            26.5f, 10.68f, 27f, 10.85f, 54f, 11.51f, 63f, 11.23f, 68.5f, 11.28f, 71f, 11.45f, 73.5f, 11.92f,
            80.5f, 13.6f, 84.5f, 15.03f, 88f, 16.62f, 91.5f, 18.7f, 95f, 21.19f, 102f, 27.14f, 114f, 38.98f,
            118.5f, 43.1f, 124f, 47.43f, 130.5f, 51.65f, 134f, 53.5f, 138f, 55.32f, 144.5f, 57.63f, 148.5f, 58.66f,
            152f, 59.31f, 159.5f, 59.89f, 165.5f, 59.71f, 171f, 58.9f, 176f, 57.44f, 181f, 55.16f, 185.5f, 52.3f,
            189f, 49.45f, 192f, 46.39f, 198f, 39.3f, 201f, 37.6f, 206f, 36.6f, 208.5f, 35.5f, 210.5f, 32.5f,
        ),
    ),
    RUM(
        "rum", 63f, 88f, throat = 16f, mouth = 50f, foil = 40f,
        floatArrayOf(
            0f, 16f, 0.5f, 17.1f, 8f, 16.9f, 9f, 15.95f, 59f, 15.95f, 63f, 16.6f, 65.5f, 18.5f,
            67.5f, 23f, 69f, 29f, 71.5f, 35.5f, 75.5f, 40f, 81f, 43f, 88f, 43.95f, 229.57f, 44.08f,
            231.62f, 43.72f, 233.43f, 42.68f, 234.49f, 41.52f, 235.21f, 40.13f, 235.57f, 38.08f,
        ),
    ),
    GIN(
        "gin", 52f, 117f, throat = 15.9f, mouth = 72f, foil = 40f,
        floatArrayOf(
            0f, 18.35f, 1.5f, 18.44f, 2f, 19.05f, 3f, 19.52f, 6f, 19.37f, 6.5f, 19.05f, 7.5f, 16.27f,
            8.5f, 15.89f, 13.5f, 15.89f, 20.5f, 15.49f, 45.5f, 14.83f, 49.5f, 14.99f, 52f, 15.45f, 54.5f, 16.43f,
            57f, 18.18f, 59.5f, 20.68f, 65.5f, 27.6f, 69f, 31.11f, 75f, 36.06f, 80f, 39.47f, 86f, 42.7f,
            92f, 45.12f, 99f, 47.19f, 106.5f, 48.55f, 111f, 48.93f, 117f, 49.05f, 189.5f, 49.01f, 192.5f, 48.92f,
            194.5f, 48.61f, 198.61f, 48.57f, 200.67f, 48.21f, 202.47f, 47.17f, 203.53f, 46.02f, 204.25f, 44.63f, 204.61f, 42.57f,
        ),
    ),
    SQUARE(
        "square", 54f, 67f, throat = 17f, mouth = 64f, foil = 40f,
        floatArrayOf(
            0f, 16.45f, 0.5f, 16.45f, 1.5f, 17.18f, 2.5f, 17.45f, 11f, 17.32f, 11.5f, 17.19f, 12f, 15.83f,
            12.5f, 16.13f, 13.5f, 16.27f, 28f, 16.34f, 50.5f, 16.76f, 52.5f, 16.92f, 54.5f, 17.47f, 56f, 18.36f,
            57f, 19.27f, 58.5f, 21.59f, 60f, 26.02f, 62.5f, 36.93f, 63.5f, 40.33f, 64f, 41.59f, 65f, 43.17f,
            66f, 43.74f, 67f, 44f, 123.5f, 43.92f, 184.5f, 43.41f, 217.53f, 43.41f, 218.55f, 43.23f, 219.46f, 42.71f,
            220.35f, 41.43f, 220.53f, 40.41f,
        ),
    ),
    VODKA(
        "vodka", 90f, 133f, throat = 14.8f, mouth = 8f, foil = 49f,
        floatArrayOf(
            0f, 12.27f, 1f, 12.27f, 2f, 13.05f, 4.5f, 13.83f, 7f, 13.78f, 7.5f, 14.02f, 8.5f, 13.74f,
            9.5f, 14.02f, 10f, 13.78f, 10.5f, 14.13f, 11f, 14.2f, 14f, 14.39f, 22.5f, 14.48f, 23f, 14.08f,
            23.5f, 12.9f, 25.5f, 12.9f, 41f, 14.47f, 45.5f, 14.76f, 85f, 14.85f, 90f, 15.19f, 93.5f, 16.24f,
            96.5f, 18.04f, 98.5f, 19.78f, 105f, 26.61f, 108.5f, 29.4f, 112f, 31.66f, 116.5f, 33.83f, 120f, 35.01f,
            123.5f, 35.79f, 128f, 36.29f, 133f, 36.44f, 196.5f, 36.35f, 278.5f, 36f, 318f, 36.07f, 329f, 36.26f,
            335.45f, 36.05f, 337.5f, 35.69f, 339.3f, 34.65f, 340.36f, 33.49f, 341.09f, 32.1f, 341.45f, 30.05f,
        ),
    ),
    LIQUEUR(
        "liqueur", 69.5f, 84f, throat = 16.5f, mouth = 12f, foil = 51f,
        floatArrayOf(
            0f, 13.11f, 1.5f, 13.11f, 2.5f, 14.11f, 3.5f, 14.19f, 4.5f, 14.69f, 7.5f, 14.84f, 8f, 15.02f,
            8.5f, 14.7f, 9.5f, 14.78f, 11.5f, 15.3f, 23f, 15.45f, 24f, 14.11f, 25f, 13.7f, 52f, 16.55f,
            69.5f, 17.41f, 70.5f, 18.31f, 72.5f, 21.38f, 73f, 21.78f, 75f, 22.39f, 76f, 23.6f, 79f, 31.17f,
            80.5f, 34.06f, 82f, 35.4f, 84f, 35.95f, 152.5f, 35.96f, 171.5f, 35.78f, 199.5f, 35.96f, 203.5f, 36.14f,
            260.5f, 35.96f, 270f, 36.14f, 294.85f, 36.14f, 296.22f, 35.9f, 297.43f, 35.2f, 298.13f, 34.43f, 298.61f, 33.51f,
            298.85f, 32.14f,
        ),
    ),
    DIGESTIF(
        "digestif", 59f, 123f, throat = 14.7f, mouth = 10f, foil = 49f,
        floatArrayOf(
            0f, 13.3f, 0.5f, 14.21f, 1f, 14.3f, 11.5f, 14.29f, 13f, 13.1f, 14f, 12.96f, 23f, 13.45f,
            26f, 13.45f, 28.5f, 13.77f, 54f, 14.73f, 59f, 15.26f, 64f, 16.06f, 73f, 18.2f, 83f, 21.8f,
            89f, 24.66f, 100f, 30.87f, 103.5f, 32.54f, 107f, 33.9f, 111.5f, 35.29f, 115.5f, 36.21f, 120f, 36.84f,
            123f, 37.05f, 130f, 37.09f, 192f, 35.93f, 275f, 34.82f, 303.53f, 34.22f, 305.58f, 33.86f, 307.39f, 32.82f,
            308.45f, 31.66f, 309.17f, 30.27f, 309.53f, 28.22f,
        ),
    ),
    SAKE(
        "sake", 61f, 170f, throat = 13.4f, mouth = 12f, foil = 24f,
        floatArrayOf(
            0f, 12.95f, 0.5f, 13.09f, 1.5f, 13.95f, 3.5f, 13.9f, 4.5f, 13.4f, 6.5f, 12.93f, 7.5f, 13.26f,
            9f, 12.66f, 11.5f, 13.91f, 18f, 13.95f, 19.5f, 13.38f, 20.5f, 12.2f, 21f, 11.95f, 27f, 11.91f,
            28f, 12.25f, 36f, 12.59f, 46f, 12.6f, 54.5f, 13.25f, 61f, 13.4f, 69f, 14.03f, 78f, 15.16f,
            86f, 16.49f, 98f, 19.5f, 106f, 22.19f, 122f, 28.1f, 133.5f, 31.67f, 145f, 34.51f, 152.5f, 35.93f,
            164.5f, 37.41f, 170.5f, 38.44f, 273f, 38.44f, 275.05f, 38.08f, 276.86f, 37.04f, 277.91f, 35.88f, 278.64f, 34.49f,
            279f, 32.44f,
        ),
    );

    val neck: Float = throat
    private val foilShare = foil
    private val points = List(measured.size / 2) { PointF(measured[2 * it + 1], measured[2 * it]) }

    /** The bottle's height in millimetres. */
    val height: Float = points.last().y

    /** Half the width of the body, in millimetres. */
    val radius: Float = points.maxOf { it.x }

    /** The foil's length on a bottle drawn `height` units tall. */
    fun capsule(height: Float): Float = foilShare * height / 286

    /**
     * The closed outline centred on `x`, from `top` to `bottom`. A measured body, neck or shoulder
     * bends the real contour instead of replacing it.
     */
    fun path(
        x: Float, top: Float, bottom: Float, radius: Float? = null, neck: Float? = null, shoulder: Pair<Float, Float>? = null,
    ): Path {
        val unit = (bottom - top) / height
        val body = radius ?: (this.radius * unit)
        val throat = neck ?: (this.neck * unit)
        val (start, end) = shoulder ?: (top + shoulderStart * unit to top + shoulderEnd * unit)
        val side = points.map { point ->
            val half = if (point.x <= this.neck) point.x * throat / this.neck
            else throat + (point.x - this.neck) * (body - throat) / (this.radius - this.neck)
            val y = when {
                point.y <= shoulderStart -> top + point.y * (start - top) / shoulderStart
                point.y <= shoulderEnd -> start + (point.y - shoulderStart) * (end - start) / (shoulderEnd - shoulderStart)
                else -> end + (point.y - shoulderEnd) * (bottom - end) / (height - shoulderEnd)
            }
            PointF(half, y)
        }
        val slopes = slopes(side)
        return Path().apply {
            moveTo(x + side[0].x, side[0].y)
            for (sign in intArrayOf(1, -1)) {
                val order = if (sign == 1) side.indices.toList() else side.indices.reversed().toList()
                if (sign == -1) lineTo(x - side[order[0]].x, side[order[0]].y)
                for ((i, j) in order.zipWithNext()) {
                    val p = side[i]
                    val q = side[j]
                    val third = (q.y - p.y) / 3
                    cubicTo(
                        x + sign * (p.x + slopes[i] * third), p.y + third, x + sign * (q.x - slopes[j] * third), q.y - third,
                        x + sign * q.x, q.y,
                    )
                }
            }
            close()
        }
    }

    /** Monotone cubic slopes (Fritsch and Carlson): a neck stays straight between two equal points. */
    private fun slopes(points: List<PointF>): List<Float> {
        val steps = points.zipWithNext { a, b -> (b.y - a.y) to (b.x - a.x) / (b.y - a.y) }
        return buildList {
            add(steps.first().second)
            steps.zipWithNext { a, b ->
                add(if (a.second * b.second <= 0) 0f else 3 * (a.first + b.first) / ((2 * b.first + a.first) / a.second + (b.first + 2 * a.first) / b.second))
            }
            add(steps.last().second)
        }
    }

    companion object {
        fun of(id: String): BottleContour? = entries.firstOrNull { it.id == id }
    }
}
