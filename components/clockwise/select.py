import esphome.codegen as cg
import esphome.config_validation as cv
from esphome.components import select
from esphome.const import CONF_ID

from . import ClockwiseComponent, clockwise_component_ns

DEPENDENCIES = ["clockwise"]
CONF_CLOCKWISE_ID = "clockwise_id"

ClockwiseSelect = clockwise_component_ns.class_(
    "ClockwiseSelect", select.Select, cg.PollingComponent
)

CONFIG_SCHEMA = (
    select.select_schema(ClockwiseSelect)
    .extend(
        {
            cv.Required(CONF_CLOCKWISE_ID): cv.use_id(ClockwiseComponent),
        }
    )
    .extend(cv.polling_component_schema("1s"))
)


async def to_code(config):
    var = cg.new_Pvariable(config[CONF_ID])
    await cg.register_component(var, config)
    await select.register_select(var, config, options=[])
    clockwise = await cg.get_variable(config[CONF_CLOCKWISE_ID])
    cg.add(var.set_clockwise(clockwise))
