## Pièces mobiles des voitures (portières, capot, pare-chocs) : écrit par tools/blender/vehicles.py.
const RIG := {
	"car_berline": {
		"bumpers": [
			{
				"at": [
					1.79,
					0.4,
					0
				],
				"width": 1.71
			},
			{
				"at": [
					-1.81,
					0.4,
					0
				],
				"width": 1.71
			}
		],
		"doors": [
			{
				"hinge": [
					0.75,
					0,
					-0.875
				],
				"length": 0.9,
				"side": -1,
				"z0": 0.38,
				"z1": 0.86
			},
			{
				"hinge": [
					0.75,
					0,
					0.875
				],
				"length": 0.9,
				"side": 1,
				"z0": 0.38,
				"z1": 0.86
			}
		],
		"hood": {
			"hinge": [
				0.85,
				0.8159,
				0
			]
		}
	},
	"car_cabriolet": {
		"bumpers": [
			{
				"at": [
					1.84,
					0.4,
					0
				],
				"width": 1.71
			},
			{
				"at": [
					-1.86,
					0.4,
					0
				],
				"width": 1.71
			}
		],
		"doors": [
			{
				"hinge": [
					0.32,
					0,
					-0.875
				],
				"length": 1.22,
				"side": -1,
				"z0": 0.36,
				"z1": 0.82
			},
			{
				"hinge": [
					0.32,
					0,
					0.875
				],
				"length": 1.22,
				"side": 1,
				"z0": 0.36,
				"z1": 0.82
			}
		],
		"hood": {
			"hinge": [
				0.42,
				0.7834,
				0
			]
		}
	},
	"car_camionnette": {
		"bumpers": [
			{
				"at": [
					1.94,
					0.4,
					0
				],
				"width": 1.86
			},
			{
				"at": [
					-1.96,
					0.4,
					0
				],
				"width": 1.86
			}
		],
		"doors": [
			{
				"hinge": [
					1.05,
					0,
					-0.95
				],
				"length": 0.5,
				"side": -1,
				"z0": 0.4,
				"z1": 1.0
			},
			{
				"hinge": [
					1.05,
					0,
					0.95
				],
				"length": 0.5,
				"side": 1,
				"z0": 0.4,
				"z1": 1.0
			}
		],
		"hood": {
			"hinge": [
				1.45,
				0.9615,
				0
			]
		}
	},
	"car_citadine": {
		"bumpers": [
			{
				"at": [
					1.49,
					0.4,
					0
				],
				"width": 1.66
			},
			{
				"at": [
					-1.51,
					0.4,
					0
				],
				"width": 1.66
			}
		],
		"doors": [
			{
				"hinge": [
					0.62,
					0,
					-0.85
				],
				"length": 1.07,
				"side": -1,
				"z0": 0.4,
				"z1": 0.95
			},
			{
				"hinge": [
					0.62,
					0,
					0.85
				],
				"length": 1.07,
				"side": 1,
				"z0": 0.4,
				"z1": 0.95
			}
		],
		"hood": {
			"hinge": [
				0.8,
				0.9104,
				0
			]
		}
	},
	"car_pickup": {
		"bumpers": [
			{
				"at": [
					1.89,
					0.4,
					0
				],
				"width": 1.81
			},
			{
				"at": [
					-1.91,
					0.4,
					0
				],
				"width": 1.81
			}
		],
		"doors": [
			{
				"hinge": [
					0.7,
					0,
					-0.925
				],
				"length": 1.1,
				"side": -1,
				"z0": 0.42,
				"z1": 1.0
			},
			{
				"hinge": [
					0.7,
					0,
					0.925
				],
				"length": 1.1,
				"side": 1,
				"z0": 0.42,
				"z1": 1.0
			}
		],
		"hood": {
			"hinge": [
				0.9,
				0.9559,
				0
			]
		}
	}
}
