#include "nav2_util/lifecycle_node.hpp"
#include "rclcpp_lifecycle/lifecycle_node.hpp"

class MyPlanner : public nav2_util::LifecycleNode {
public:
  MyPlanner() : nav2_util::LifecycleNode("my_planner") {}
};

class OtherPlanner : public rclcpp_lifecycle::LifecycleNode {
public:
  OtherPlanner() : rclcpp_lifecycle::LifecycleNode("other") {}
};
