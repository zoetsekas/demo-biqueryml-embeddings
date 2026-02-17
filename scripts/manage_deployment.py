import argparse
import sys
from google.cloud import aiplatform


def main():
    parser = argparse.ArgumentParser(
        description="Manage Vertex AI model deployment for HF TEI embeddings"
    )
    parser.add_argument(
        "--operation",
        required=True,
        choices=[
            "create-endpoint",
            "upload",
            "deploy",
            "undeploy",
            "delete",
            "delete-endpoint",
            "deploy-all",
            "destroy-all",
        ],
    )
    parser.add_argument("--project_id", required=True)
    parser.add_argument("--region", required=True)
    parser.add_argument("--endpoint_id", help="Endpoint ID (for deploy/undeploy)")
    parser.add_argument("--hf_model_id", help="Hugging Face Model ID for upload")
    parser.add_argument("--container_uri", help="Container image URI for upload")
    parser.add_argument("--display_name", default="tei-embeddings")
    parser.add_argument("--machine_type", default="n1-standard-4")
    parser.add_argument("--accelerator_type", default="NVIDIA_TESLA_T4")
    parser.add_argument("--accelerator_count", type=int, default=1)

    args = parser.parse_args()

    print(
        f"Initializing Vertex AI with project={args.project_id}, location={args.region}"
    )
    aiplatform.init(project=args.project_id, location=args.region)

    try:
        if args.operation == "create-endpoint":
            _create_endpoint(args)
        elif args.operation == "upload":
            _upload_model(args)
        elif args.operation == "deploy":
            _deploy_model(args)
        elif args.operation == "undeploy":
            _undeploy_model(args)
        elif args.operation == "delete":
            _delete_model(args)
        elif args.operation == "delete-endpoint":
            _delete_endpoint(args)
        elif args.operation == "deploy-all":
            endpoint = _create_endpoint(args)
            _upload_model(args)
            args.endpoint_id = endpoint.resource_name
            _deploy_model(args)
        elif args.operation == "destroy-all":
            _undeploy_and_cleanup(args)
    except Exception as e:
        print(f"Error executing operation {args.operation}: {e}")
        sys.exit(1)


def _create_endpoint(args):
    endpoints = aiplatform.Endpoint.list(
        filter=f'display_name="{args.display_name}"'
    )
    if endpoints:
        print(
            f"Endpoint '{args.display_name}' already exists: {endpoints[0].resource_name}"
        )
        return endpoints[0]

    print(f"Creating endpoint '{args.display_name}'...")
    endpoint = aiplatform.Endpoint.create(display_name=args.display_name)
    print(f"Endpoint created: {endpoint.resource_name}")
    return endpoint


def _upload_model(args):
    if not args.hf_model_id or not args.container_uri:
        raise ValueError("hf_model_id and container_uri are required for upload")

    existing_models = aiplatform.Model.list(
        filter=f'display_name="{args.display_name}"'
    )
    if existing_models:
        print(
            f"Model '{args.display_name}' already exists: {existing_models[0].resource_name}. Skipping."
        )
        return existing_models[0]

    print(f"Uploading model {args.hf_model_id} (container: {args.container_uri})...")
    model = aiplatform.Model.upload(
        display_name=args.display_name,
        serving_container_image_uri=args.container_uri,
        serving_container_environment_variables={
            "MODEL_ID": args.hf_model_id,
        },
        serving_container_ports=[8080],
        sync=True,
    )
    print(f"Model uploaded: {model.resource_name}")
    return model


def _deploy_model(args):
    if not args.endpoint_id:
        endpoints = aiplatform.Endpoint.list(
            filter=f'display_name="{args.display_name}"'
        )
        if not endpoints:
            raise ValueError(
                f"No endpoint found with display name '{args.display_name}'. Create one first."
            )
        endpoint = endpoints[0]
    else:
        endpoint = aiplatform.Endpoint(endpoint_name=args.endpoint_id)

    models = aiplatform.Model.list(filter=f'display_name="{args.display_name}"')
    if not models:
        raise ValueError(
            f"Model '{args.display_name}' not found. Please upload first."
        )
    models.sort(key=lambda x: x.create_time, reverse=True)
    model = models[0]
    print(f"Found model: {model.resource_name}")

    deployed_models = endpoint.list_models()
    for dm in deployed_models:
        if dm.model == model.resource_name:
            print("Model already deployed to endpoint. Skipping.")
            return

    print(f"Deploying model to endpoint {endpoint.resource_name}...")
    endpoint.deploy(
        model=model,
        deployed_model_display_name=args.display_name,
        machine_type=args.machine_type,
        accelerator_type=args.accelerator_type,
        accelerator_count=args.accelerator_count,
        min_replica_count=1,
        max_replica_count=1,
        traffic_split={"0": 100},
        sync=True,
    )
    print(f"Model deployed successfully!")
    print(
        f"Endpoint URL: https://{args.region}-aiplatform.googleapis.com/v1/{endpoint.resource_name}"
    )


def _undeploy_model(args):
    endpoints = aiplatform.Endpoint.list(
        filter=f'display_name="{args.display_name}"'
    )
    if not endpoints:
        print(f"No endpoint found. Nothing to undeploy.")
        return
    endpoint = endpoints[0]
    print(f"Undeploying all models from {endpoint.resource_name}...")
    endpoint.undeploy_all(sync=True)
    print("All models undeployed.")


def _delete_model(args):
    models = aiplatform.Model.list(filter=f'display_name="{args.display_name}"')
    for model in models:
        print(f"Deleting model {model.resource_name}...")
        model.delete()
    if models:
        print("Model deletion complete.")
    else:
        print("No models found to delete.")


def _delete_endpoint(args):
    endpoints = aiplatform.Endpoint.list(
        filter=f'display_name="{args.display_name}"'
    )
    for endpoint in endpoints:
        print(f"Deleting endpoint {endpoint.resource_name}...")
        endpoint.delete(force=True)
    if endpoints:
        print("Endpoint deletion complete.")
    else:
        print("No endpoints found to delete.")


def _undeploy_and_cleanup(args):
    print("=== Destroying all Vertex AI resources ===")
    _undeploy_model(args)
    _delete_model(args)
    _delete_endpoint(args)
    print("=== Cleanup complete ===")


if __name__ == "__main__":
    main()
