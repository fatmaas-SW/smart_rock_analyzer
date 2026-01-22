import board
import busio
import adafruit_tcs34725

# I2C setup
i2c = busio.I2C(board.SCL, board.SDA)
sensor = adafruit_tcs34725.TCS34725(i2c)

def get_color():
    """Return RGB values from TCS34725"""
    r, g, b = sensor.color_rgb_bytes
    return r, g, b
