// Typed ReScript bindings to React Native primitives.
// On iOS/Android (Metro/Expo) these resolve directly to `react-native`.
// In browser preview (Vite), `react-native` is aliased to `./src/rn-web-shim.jsx`.

type style = ReactDOM.Style.t

module SafeAreaView = {
  @module("react-native") @react.component
  external make: (
    ~style: style=?,
    ~children: React.element=?,
  ) => React.element = "SafeAreaView"
}

module View = {
  @module("react-native") @react.component
  external make: (
    ~style: style=?,
    ~testID: string=?,
    ~children: React.element=?,
  ) => React.element = "View"
}

module ScrollView = {
  @module("react-native") @react.component
  external make: (
    ~style: style=?,
    ~contentContainerStyle: style=?,
    ~children: React.element=?,
  ) => React.element = "ScrollView"
}

module Text = {
  @module("react-native") @react.component
  external make: (
    ~style: style=?,
    ~children: React.element=?,
  ) => React.element = "Text"
}

module Pressable = {
  @module("react-native") @react.component
  external make: (
    ~style: style=?,
    ~onPress: unit => unit=?,
    ~disabled: bool=?,
    ~accessibilityLabel: string=?,
    ~children: React.element=?,
  ) => React.element = "Pressable"
}

module TextInput = {
  @module("react-native") @react.component
  external make: (
    ~style: style=?,
    ~value: string=?,
    ~placeholder: string=?,
    ~onChangeText: string => unit=?,
    ~keyboardType: string=?,
    ~multiline: bool=?,
  ) => React.element = "TextInput"
}

module Switch = {
  @module("react-native") @react.component
  external make: (
    ~value: bool,
    ~onValueChange: bool => unit,
    ~accessibilityLabel: string=?,
  ) => React.element = "Switch"
}

module Linking = {
  @module("react-native") @scope("Linking")
  external openURL: string => promise<unit> = "openURL"
}
